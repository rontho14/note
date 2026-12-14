import NoteCore
import NoteCoreTesting
import NoteStore

extension SQLiteNoteStorage {
    func results(_ typed: String) async throws -> SearchResults {
        try await search(typed).results()
    }

    func notesFoundAsTyped(_ typed: String) async throws -> [NoteID] {
        guard case .found(let results) = try await search(typed), results.match == .asTyped else {
            return []
        }
        return results.found.map(\.id)
    }
}
