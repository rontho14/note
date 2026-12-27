#if E2E
    import Foundation
    import NoteCore
    import NoteStore

    enum E2EHooks {
        static func openStorage(at location: URL) throws(NoteStorageError) -> any NoteStorage {
            emptyDatabaseFolderIfAsked(holding: location)
            damageDatabaseIfAsked(at: location)
            let storage = try NoteDatabase.openOnDisk(at: location)
            seedNotesIfAsked(into: storage)
            seedTrashIfAsked(into: storage)
            return failingSavesIfAsked(of: storage)
        }

        private static func damageDatabaseIfAsked(at location: URL) {
            guard ProcessInfo.processInfo.arguments.contains("-damage-storage") else {
                return
            }
            do {
                try Data(repeating: 0x2A, count: 4_096).write(to: location)
            } catch {
                fatalError("-damage-storage couldn't write \(location.path): \(error)")
            }
        }

        private static func failingSavesIfAsked(of storage: SQLiteNoteStorage) -> any NoteStorage {
            guard let argument = argument(after: "-fail-saves") else {
                return storage
            }
            guard let count = Int(argument), count > 0 else {
                fatalError("-fail-saves needs a positive count")
            }
            return FullPhoneStorage(storage, failingSaves: count)
        }

        private static func emptyDatabaseFolderIfAsked(holding location: URL) {
            guard ProcessInfo.processInfo.arguments.contains("-reset-storage") else {
                return
            }
            let fileManager = FileManager.default
            let folder = location.deletingLastPathComponent()
            do {
                for file in try fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
                    try fileManager.removeItem(at: file)
                }
            } catch {
                fatalError("-reset-storage couldn't empty \(folder.path): \(error)")
            }
        }

        private static func seedNotesIfAsked(into storage: any NoteStorage) {
            guard let argument = argument(after: "-seed-notes") else {
                return
            }
            guard let count = Int(argument), count > 0 else {
                fatalError("-seed-notes needs a positive count")
            }
            let notes = (0..<count).map { index in
                let modified = longAgo.addingTimeInterval(-60 * Double(index))
                return Note(
                    id: NoteID(rawValue: UUID()), text: seededText(index), cursor: 0, createdAt: modified,
                    modifiedAt: modified)
            }
            startSaving(notes, into: storage, for: "-seed-notes")
        }

        private static func seedTrashIfAsked(into storage: any NoteStorage) {
            guard let argument = argument(after: "-seed-trash") else {
                return
            }
            let launch = Date.now
            let notes = argument.split(separator: ",").map { entry in
                let parts = entry.split(separator: ":")
                guard parts.count == 2, let kind = SeededKind(rawValue: String(parts[0])), let days = Int(parts[1])
                else {
                    fatalError("-seed-trash entries are saved:<days> or draft:<days>, not \(entry)")
                }
                return Note(
                    id: NoteID(rawValue: UUID()), text: "Trashed \(kind.rawValue) \(days)", cursor: 0,
                    createdAt: longAgo, modifiedAt: longAgo, saveState: kind == .saved ? .saved(at: longAgo) : .draft,
                    trashState: .trashed(at: launch - Double(days) * TrashExpiry.day))
            }
            startSaving(notes, into: storage, for: "-seed-trash")
        }

        private static let longAgo = Date(timeIntervalSince1970: 1_767_225_600)

        private static func argument(after flag: String) -> String? {
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of: flag) else {
                return nil
            }
            guard arguments.indices.contains(index + 1) else {
                fatalError("\(flag) needs a value after it")
            }
            return arguments[index + 1]
        }

        private enum SeededKind: String {
            case saved, draft
        }

        private static func startSaving(_ notes: [Note], into storage: any NoteStorage, for flag: String) {
            Task {
                do {
                    try await storage.save(contentsOf: notes)
                } catch {
                    fatalError("\(flag) couldn't save the notes: \(error)")
                }
            }
        }

        private static func seededText(_ index: Int) -> String {
            switch index % 3 {
            case 0: "Seeded \(index)"
            case 1: "Seeded \(index) " + String(repeating: "on one long line that runs past the screen ", count: 4)
            default: (1...12).map { "Seeded \(index), line \($0)" }.joined(separator: "\n")
            }
        }
    }

    private actor FullPhoneStorage: NoteStorage {
        private let wrapped: SQLiteNoteStorage
        private var savesToFail: Int

        init(_ wrapped: SQLiteNoteStorage, failingSaves: Int) {
            self.wrapped = wrapped
            savesToFail = failingSaves
        }

        func save(contentsOf notes: [Note]) async throws {
            try failIfAsked()
            try await wrapped.save(contentsOf: notes)
        }

        func save(_ note: Note, in drawer: NoteDrawer) async throws {
            try failIfAsked()
            try await wrapped.save(note, in: drawer)
        }

        private func failIfAsked() throws {
            guard savesToFail == 0 else {
                savesToFail -= 1
                throw NoteStorageError.phoneIsFull
            }
        }

        func note(id: NoteID) async throws -> Note? {
            try await wrapped.note(id: id)
        }

        func deletePermanently(id: NoteID) async throws {
            try await wrapped.deletePermanently(id: id)
        }

        func moveToTrash(id: NoteID, now: Date) async throws {
            try await wrapped.moveToTrash(id: id, now: now)
        }

        func restoreFromTrash(id: NoteID) async throws {
            try await wrapped.restoreFromTrash(id: id)
        }

        func rename(id: NoteID, title: String?) async throws {
            try await wrapped.rename(id: id, title: title)
        }

        func drawer(of id: NoteID) async throws -> NoteDrawer? {
            try await wrapped.drawer(of: id)
        }

        func move(id: NoteID, to drawer: NoteDrawer) async throws {
            try await wrapped.move(id: id, to: drawer)
        }

        func mostRecentUnsavedNote(modifiedAfter cutoff: Date) async throws -> Note? {
            try await wrapped.mostRecentUnsavedNote(modifiedAfter: cutoff)
        }

        nonisolated func noteSummaries() -> any AsyncSequence<[NoteSummary], any Error> {
            wrapped.noteSummaries()
        }

        nonisolated func newestNotes(
            in limits: [NoteDrawer: Int]
        ) -> any AsyncSequence<[NoteDrawer: [NoteSummary]], any Error> {
            wrapped.newestNotes(in: limits)
        }

        nonisolated func trashSummaries() -> any AsyncSequence<[TrashedNoteSummary], any Error> {
            wrapped.trashSummaries()
        }

        func purgeTrash(trashedBefore cutoff: Date) async throws {
            try await wrapped.purgeTrash(trashedBefore: cutoff)
        }

        func search(_ typed: String) async throws -> SearchOutcome {
            try await wrapped.search(typed)
        }

        nonisolated func drawerLists() -> any AsyncSequence<DrawerList, any Error> {
            wrapped.drawerLists()
        }

        func nameDrawer(id: DrawerID, name: String) async throws {
            try await wrapped.nameDrawer(id: id, name: name)
        }

        func orderDrawers(_ ids: [DrawerID]) async throws {
            try await wrapped.orderDrawers(ids)
        }

        func deleteDrawer(id: DrawerID) async throws {
            try await wrapped.deleteDrawer(id: id)
        }
    }
#endif
