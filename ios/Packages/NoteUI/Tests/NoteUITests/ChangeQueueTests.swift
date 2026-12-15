import NoteCore
import NoteCoreTesting
import NoteStore
import NoteStoreTesting
import Testing

@testable import NoteUI

@MainActor
struct ChangeQueueTests {
    @Test func aChangeQueuedAfterOneThatFailedStillRuns() async throws {
        let storage = try NoteDatabase.openInMemory()
        let queue = ChangeQueue(storage: storage)
        let note = Note.sample("kept")

        await #expect(throws: RefusedChange.self) {
            try await queue.run { _ in throw RefusedChange() }
        }
        try await queue.run { try await $0.save(note) }

        #expect(try await storage.note(id: note.id)?.text == "kept")
    }
}

private struct RefusedChange: Error {}
