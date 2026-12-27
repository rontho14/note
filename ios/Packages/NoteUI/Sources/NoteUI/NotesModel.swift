import Foundation
import NoteCore
import Observation

@Observable
final class NotesModel {
    static let tintDuration: Duration = .milliseconds(1_500)
    static let undoDuration: Duration = .seconds(4)

    private(set) var summaries = StoreRead<[NoteSummary]>.reading
    private(set) var moveSheet = Showing<NoteToMove>.hidden
    var renameSheet: Showing<String> {
        if case .up(_, let title) = renaming { .shown(title) } else { .hidden }
    }
    var justSaved: Showing<NoteID> { saved.showing }
    var undoable: Showing<NoteID> { trashed.showing }

    var justSavedRow: Showing<NoteID> {
        guard case .shown(let id) = justSaved, case .read(let summaries) = summaries,
            summaries.contains(where: { $0.id == id })
        else {
            return .hidden
        }
        return .shown(id)
    }

    private let changes: ChangeQueue
    private var renaming = Renaming.down
    private let saved = FadingValue<NoteID>(lasting: NotesModel.tintDuration)
    private let trashed = FadingValue<NoteID>(lasting: NotesModel.undoDuration)

    init(changes: ChangeQueue) {
        self.changes = changes
    }

    func follow() async throws {
        for try await summaries in changes.noteSummaries() {
            self.summaries = .read(summaries)
        }
    }

    func showSaved(_ id: NoteID) {
        saved.show(id)
    }

    func moveToTrash(_ id: NoteID, now: Date) async throws {
        try await changes.run { try await $0.moveToTrash(id: id, now: now) }
        trashed.show(id)
    }

    func startRenaming(_ id: NoteID) async throws {
        if let stored = try await changes.run({ try await $0.note(id: id) }) {
            renaming = .up(id: id, title: stored.titleInTheField)
        }
    }

    func stopRenaming() {
        renaming = .down
    }

    func finishRenaming(typed: String) async throws {
        guard case .up(let id, _) = renaming else {
            return
        }
        renaming = .down
        let title = Note.title(typed: typed)
        do {
            try await changes.run { try await $0.rename(id: id, title: title) }
        } catch {
            if case .down = renaming {
                renaming = .up(id: id, title: typed)
            }
            throw error
        }
    }

    func startMoving(_ id: NoteID) async throws {
        if let drawer = try await changes.run({ try await $0.drawer(of: id) }) {
            moveSheet = .shown(NoteToMove(id: id, drawer: drawer))
        }
    }

    func stopMoving() {
        moveSheet = .hidden
    }

    func finishMoving(to drawer: NoteDrawer) async throws {
        guard case .shown(let note) = moveSheet else {
            return
        }
        moveSheet = .hidden
        if drawer != note.drawer {
            try await changes.run { try await $0.move(id: note.id, to: drawer) }
        }
    }

    func undo(_ id: NoteID) async throws {
        trashed.clear()
        try await changes.run { try await $0.restoreFromTrash(id: id) }
    }

    func holdUndo() {
        trashed.pause()
    }

    func releaseUndo() {
        trashed.resume()
    }

    func dismissUndo() {
        trashed.clear()
    }
}

struct NoteToMove: Equatable, Identifiable {
    let id: NoteID
    let drawer: NoteDrawer
}

private enum Renaming {
    case down
    case up(id: NoteID, title: String)
}

extension Note {
    var titleInTheField: String {
        title ?? ""
    }
}
