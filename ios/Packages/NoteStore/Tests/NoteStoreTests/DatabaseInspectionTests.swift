import Foundation
import GRDB
import NoteCore
import NoteCoreTesting
import NoteStore
import Testing

struct DatabaseInspectionTests {
    let folder: TemporaryFolder
    let location: URL
    let kept = Note.sample("kept")

    init() async throws {
        folder = try TemporaryFolder()
        location = folder.url.appending(path: "notes.sqlite")
        try await NoteDatabase.openOnDisk(at: location).save(kept)
    }

    @Test func emptyNotesWrittenPastTheStoreAreFound() async throws {
        let empty = UUID()
        try await write(
            """
            INSERT INTO note (id, text, createdAt, modifiedAt)
            VALUES (\(empty), \("\t\r\n"), \(Date.milliseconds(1)), \(Date.milliseconds(1)))
            """
        )

        #expect(
            try await NoteDatabase.invariantViolations(inDatabaseAt: location) == [.emptyNote(NoteID(rawValue: empty))])
    }

    @Test func aDatabaseWrittenThroughTheStoreBreaksNoInvariant() async throws {
        #expect(try await NoteDatabase.invariantViolations(inDatabaseAt: location) == [])
    }

    @Test func aNoteMissingFromTheIndexAndAnEntryWithNoNoteAreFound() async throws {
        let unindexed = UUID()
        let text = "past the index"
        try await write(
            """
            INSERT INTO note (id, text, createdAt, modifiedAt)
            VALUES (\(unindexed), \(text), \(Date.milliseconds(1)), \(Date.milliseconds(1)))
            """
        )
        try await write(
            """
            INSERT INTO noteSearch (noteSearch, rowid, title, text)
            SELECT 'delete', rowid, title, text FROM note WHERE id = \(unindexed)
            """
        )
        try await write("INSERT INTO noteSearch (rowid, title, text) VALUES (9999, NULL, \("no note"))")

        #expect(
            try await NoteDatabase.invariantViolations(inDatabaseAt: location) == [
                .notIndexed(NoteID(rawValue: unindexed)), .indexedWithNoNote(rowID: 9999),
            ])
    }

    @Test func aNoteInADrawerThatDoesNotExistIsFound() async throws {
        var unchecked = Configuration()
        unchecked.foreignKeysEnabled = false
        let missing = UUID()
        try await DatabaseQueue(path: location.path, configuration: unchecked).write { db in
            try db.execute(literal: "UPDATE note SET drawerID = \(missing)")
        }

        #expect(try await NoteDatabase.invariantViolations(inDatabaseAt: location) == [.inNoDrawer(kept.id)])
    }

    @Test func aMigrationThisBuildDoesNotKnowIsNamed() async throws {
        try await write("INSERT INTO grdb_migrations (identifier) VALUES (\("from-a-newer-build"))")

        await #expect(throws: DatabaseInspectionError.unknownMigrations(["from-a-newer-build"])) {
            try await NoteDatabase.invariantViolations(inDatabaseAt: location)
        }
    }

    @Test func aMissingDatabaseIsAnErrorAndIsNotCreated() async throws {
        let missing = folder.url.appending(path: "elsewhere.sqlite")

        await #expect(throws: DatabaseError.self) {
            try await NoteDatabase.invariantViolations(inDatabaseAt: missing)
        }
        #expect(!FileManager.default.fileExists(atPath: missing.path))
    }

    private func write(_ sql: SQL) async throws {
        try await DatabaseQueue(path: location.path).write { try $0.execute(literal: sql) }
    }
}
