import Foundation
import GRDB
import NoteCore
import NoteCoreTesting
import Testing

@testable import NoteStore

struct PermanentDeletionTests {
    let folder: TemporaryFolder
    let location: URL
    let storage: SQLiteNoteStorage

    init() throws {
        folder = try TemporaryFolder()
        location = folder.url.appending(path: "notes.sqlite")
        storage = try NoteDatabase.openOnDisk(at: location)
    }

    @Test func aPurgedNoteLeavesNoWordOfItsTextInAnyFile() async throws {
        let others = (0..<200).map { Note.sample("kept number \($0)") }
        var secret = Note.sample("zyxfirst wording")
        try await storage.save(contentsOf: others + [secret])
        secret.text = "zyxsecond wording " + String(repeating: "that runs over many pages ", count: 2_000)
        secret.title = "zyxtitle"
        try await storage.save(secret.trashed(now: .minutes(1)))
        #expect(try filesHolding("zyx") != [])

        try await storage.purgeTrash(trashedBefore: .minutes(2))

        #expect(try filesHolding("zyx") == [])
        #expect(try await storage.results("kept number 7").found.isEmpty == false)
    }

    @Test func aDraftErasedForGoodLeavesNoTraceAfterTheNextPurge() async throws {
        let draft = Note.sample("zyxdraft")
        try await storage.save(contentsOf: [draft, Note.sample("kept")])
        try await storage.deletePermanently(id: draft.id)

        try await storage.purgeTrash(trashedBefore: .minutes(2))

        #expect(try filesHolding("zyx") == [])
    }

    @Test func theCopyFromBeforeAMigrationGoesWithTheFirstNoteItHoldsThatIsDeletedForGood() async throws {
        let older = Note.sample("older", createdAt: .now - 60, trashState: .trashed(at: .minutes(1)))
        let newer = Note.sample("newer", createdAt: .now + 60)
        try await storage.save(contentsOf: [older, newer])
        let copy = folder.url.appending(path: "notes.before-v9.sqlite")
        try Data("copy".utf8).write(to: copy)

        try await storage.deletePermanently(id: newer.id)
        #expect(FileManager.default.fileExists(atPath: copy.path), "the copy never held a note written after it")

        try await storage.purgeTrash(trashedBefore: .minutes(2))
        #expect(!FileManager.default.fileExists(atPath: copy.path))
    }

    private func filesHolding(_ word: String) throws -> [String] {
        try FileManager.default.contentsOfDirectory(at: folder.url, includingPropertiesForKeys: nil)
            .filter { try Data(contentsOf: $0).range(of: Data(word.utf8)) != nil }
            .map(\.lastPathComponent).sorted()
    }
}
