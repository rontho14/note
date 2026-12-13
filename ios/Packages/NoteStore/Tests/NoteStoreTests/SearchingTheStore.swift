import NoteCore
import NoteCoreTesting
import NoteStore

extension SQLiteNoteStorage {
    /// The results of searching for `typed`, which has to find a note.
    func results(_ typed: String) async throws -> SearchResults {
        try await search(typed).results()
    }

    /// The notes searching for `typed` finds as typed, newest first: none when it finds no note, or finds notes only by
    /// close words.
    func notesFoundAsTyped(_ typed: String) async throws -> [NoteID] {
        guard case .found(let results) = try await search(typed), results.match == .asTyped else {
            return []
        }
        return results.found.map(\.id)
    }
}
