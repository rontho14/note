import Foundation
import GRDB
import NoteCore
import NoteCoreTesting
import Testing

@testable import NoteStore

struct StorageFailureTests {
    let database: DatabaseQueue
    let storage: SQLiteNoteStorage

    init() throws {
        database = try DatabaseQueue()
        storage = try NoteDatabase.migrated(database, by: migrator, copies: .neverMade)
    }

    @Test func aDamagedRowFailsEveryReadWithoutItsText() async throws {
        let note = Note.sample("private words", title: "private title", trashState: .trashed(at: .minutes(1)))
        try await storage.save(note)
        try await database.write {
            try $0.execute(sql: "UPDATE note SET modifiedAt = 'damaged', trashedAt = 'damaged'")
        }

        await expectAFailureWithoutTheText { _ = try await storage.note(id: note.id) }
        await expectAFailureWithoutTheText {
            for try await _ in storage.trashSummaries() {}
        }
        try await database.write { try $0.execute(sql: "UPDATE note SET modifiedAt = createdAt") }
        await expectAFailureWithoutTheText {
            for try await _ in storage.trashSummaries() {}
        }
        try await database.write {
            try $0.execute(sql: "UPDATE note SET modifiedAt = 'damaged', trashedAt = NULL")
        }
        await expectAFailureWithoutTheText {
            for try await _ in storage.noteSummaries() {}
        }
        await expectAFailureWithoutTheText { _ = try await storage.search("private") }
    }

    @Test func aFullPhoneRefusesTheSaveAndKeepsTheNoteAsItWas() async throws {
        var note = Note.sample("stored")
        try await storage.save(note)
        try await database.write { db in
            let pages = try Int.fetchOne(db, sql: "PRAGMA page_count") ?? 0
            try db.execute(sql: "PRAGMA max_page_count = \(pages)")
        }

        note.text = String(repeating: "more than the space left ", count: 10_000)

        await #expect(throws: NoteStorageError.phoneIsFull) { try await storage.save(note) }
        #expect(try await storage.note(id: note.id)?.text == "stored")
    }

    private func expectAFailureWithoutTheText(
        sourceLocation: SourceLocation = #_sourceLocation, _ read: () async throws -> Void
    ) async {
        do {
            try await read()
            Issue.record("the damaged row was read", sourceLocation: sourceLocation)
        } catch {
            #expect(error is NoteStorageError, sourceLocation: sourceLocation)
            #expect(!String(reflecting: error).contains("private"), sourceLocation: sourceLocation)
        }
    }
}
