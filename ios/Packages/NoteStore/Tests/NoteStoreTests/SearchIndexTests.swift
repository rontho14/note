import Foundation
import GRDB
import NoteCore
import NoteCoreTesting
import NoteStore
import Testing

/// The search index follows every way a note is written, in the same transaction.
struct SearchIndexTests {
    let folder: TemporaryFolder
    let location: URL
    let storage: SQLiteNoteStorage

    init() throws {
        folder = try TemporaryFolder()
        location = folder.url.appending(path: "notes.sqlite")
        storage = try NoteDatabase.openOnDisk(at: location)
    }

    @Test func theIndexFollowsANoteThroughEveryWriteUntilItIsDeleted() async throws {
        let id = NoteID(rawValue: UUID())
        try await storage.save(Note.sample("Buy oranges", id: id))
        #expect(try await notes(matching: "oranges") == [id])
        #expect(try await NoteDatabase.invariantViolations(inDatabaseAt: location) == [])

        try await storage.save(Note.sample("Buy lemons", id: id))
        #expect(try await notes(matching: "oranges") == [])
        #expect(try await notes(matching: "lemons") == [id])

        try await storage.rename(id: id, title: "Groceries")
        #expect(try await notes(matching: "groceries") == [id])

        try await storage.moveToTrash(id: id, now: .milliseconds(1))
        try await storage.restoreFromTrash(id: id)
        #expect(try await notes(matching: "lemons") == [id])
        #expect(try await NoteDatabase.invariantViolations(inDatabaseAt: location) == [])

        try await storage.deletePermanently(id: id)
        #expect(try await notes(matching: "lemons") == [])
        #expect(try await NoteDatabase.invariantViolations(inDatabaseAt: location) == [])
    }

    @Test func purgingTheTrashTakesItsNotesOutOfTheIndex() async throws {
        try await storage.save(Note.sample("Old receipt", trashedAt: .milliseconds(1)))

        try await storage.purgeTrash(trashedBefore: .milliseconds(2))

        #expect(try await NoteDatabase.invariantViolations(inDatabaseAt: location) == [])
    }

    private func notes(matching word: String) async throws -> [NoteID] {
        try await DatabaseQueue(path: location.path).read { db in
            try db.noteIDsIndexed(under: word).map(NoteID.init(rawValue:))
        }
    }
}
