public import Foundation

public enum NoteStorageError: Error, Equatable {
    case emptyNote
    case phoneIsFull
    case sqlite(resultCode: Int32)
    case system(domain: String, code: Int)

    public init(_ error: any Error) {
        if let known = error as? NoteStorageError {
            self = known
            return
        }
        let error = error as NSError
        switch (error.domain, error.code) {
        case (NSCocoaErrorDomain, CocoaError.Code.fileWriteOutOfSpace.rawValue), (NSPOSIXErrorDomain, Int(ENOSPC)):
            self = .phoneIsFull
        default:
            self = .system(domain: error.domain, code: error.code)
        }
    }
}

public protocol NoteStorage: Sendable {
    func save(contentsOf notes: [Note]) async throws
    func save(_ note: Note, in drawer: NoteDrawer) async throws
    func note(id: NoteID) async throws -> Note?
    func deletePermanently(id: NoteID) async throws
    func moveToTrash(id: NoteID, now: Date) async throws
    func restoreFromTrash(id: NoteID) async throws
    func rename(id: NoteID, title: String?) async throws
    func drawer(of id: NoteID) async throws -> NoteDrawer?
    func move(id: NoteID, to drawer: NoteDrawer) async throws
    func mostRecentUnsavedNote(modifiedAfter cutoff: Date) async throws -> Note?
    func noteSummaries() -> any AsyncSequence<[NoteSummary], any Error>
    func newestNotes(in limits: [NoteDrawer: Int]) -> any AsyncSequence<[NoteDrawer: [NoteSummary]], any Error>
    func trashSummaries() -> any AsyncSequence<[TrashedNoteSummary], any Error>
    func purgeTrash(trashedBefore cutoff: Date) async throws
    func search(_ typed: String) async throws -> SearchOutcome
    func drawerLists() -> any AsyncSequence<DrawerList, any Error>
    func nameDrawer(id: DrawerID, name: String) async throws
    func orderDrawers(_ ids: [DrawerID]) async throws
    func deleteDrawer(id: DrawerID) async throws
}

extension NoteStorage {
    public func save(_ note: Note) async throws {
        try await save(contentsOf: [note])
    }
}
