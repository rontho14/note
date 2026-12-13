import Foundation
import NoteCore
import NoteCoreTesting
import NoteStore
import NoteStoreTesting
import Testing

struct SearchTests {
    let storage: SQLiteNoteStorage

    init() throws {
        storage = try NoteDatabase.openInMemory()
    }

    @Test(arguments: ["caf", "cafe", "CAFÉ", "ana", "Café com"])
    func aWordMatchesTheStartOfAWordInAnyCaseWithOrWithoutAccents(typed: String) async throws {
        let note = Note.sample("Café com a Ana")
        try await storage.save(note)

        #expect(try await storage.results(typed).asTyped.map(\.id) == [note.id])
    }

    @Test func everyWordHasToMatch() async throws {
        let apple = Note.sample("red apple")
        try await storage.save(contentsOf: [apple, Note.sample("red car")])

        #expect(try await storage.results("red app").asTyped.map(\.id) == [apple.id])
    }

    @Test func aWordMatchesInTheTitle() async throws {
        let note = Note.sample("Milk and eggs", title: "Groceries")
        try await storage.save(note)

        #expect(try await storage.results("groc").asTyped.map(\.id) == [note.id])
    }

    @Test func theLineShowsTheWordsAsTheIndexFoldedThem() async throws {
        let note = Note.sample("Cafe, STRASSE, straße and ﬁnal")
        try await storage.save(note)

        let result = try #require(try await storage.results("CAFÉ, Straße ﬁnal").asTyped.first)

        guard case .matched(let tinted) = result.line.place else {
            Issue.record("\(result.line.place) tints nothing")
            return
        }
        #expect(tinted.map { String(result.line.shown[$0]) } == ["Cafe", "straße", "ﬁnal"])
    }

    @Test(arguments: [("a AND", 1), ("NEAR(", 1), ("-x", 1), ("red OR", 0)])
    func whateverIsTypedIsSearchedAsWords(typed: String, found: Int) async throws {
        try await storage.save(contentsOf: [Note.sample("apples and pears, nearby"), Note.sample("xylophone")])

        #expect(try await storage.results(typed).asTyped.count == found)
    }

    @Test(arguments: ["\"", "*", "´", " , "])
    func typingNoWordAsTheIndexSplitsWordsSearchesNothing(typed: String) async throws {
        try await storage.save(Note.sample("apples"))

        #expect(try await storage.search(typed) == .noWords)
    }

    @Test func draftsAndSavedNotesAreFoundNewestFirstAndTheTrashIsNot() async throws {
        let draft = Note.sample("old receipt", modifiedAt: .milliseconds(3))
        let saved = Note.sample("receipt for the bike", modifiedAt: .milliseconds(2), savedAt: .milliseconds(2))
        let trashed = Note.sample("receipt, trashed", modifiedAt: .milliseconds(4), trashedAt: .milliseconds(5))
        try await storage.save(contentsOf: [saved, trashed, draft])

        #expect(try await storage.results("receipt").asTyped.map(\.id) == [draft.id, saved.id])
    }

    @Test func aNoteRestoredFromTheTrashIsFoundAgain() async throws {
        let note = Note.sample("receipt", trashedAt: .milliseconds(5))
        try await storage.save(note)

        try await storage.restoreFromTrash(id: note.id)

        #expect(try await storage.results("receipt").asTyped.map(\.id) == [note.id])
    }

    @Test func aSearchReturnsTheNewestNotesUpToTheLimitAndSaysTheLimitCutThem() async throws {
        let notes = (0...SearchResults.limit).map { Note.sample("milk \($0)", modifiedAt: .milliseconds(Int64($0))) }
        try await storage.save(contentsOf: notes)

        let found = try await storage.results("milk")

        #expect(found.asTyped.map(\.id) == notes.reversed().prefix(SearchResults.limit).map(\.id))
        #expect(found.extent == .cutAtTheLimit)
    }

    @Test func aSearchUnderTheLimitIsComplete() async throws {
        try await storage.save(contentsOf: (1...SearchResults.limit).map { Note.sample("milk \($0)") })

        let found = try await storage.results("milk")

        #expect(found.asTyped.count == SearchResults.limit)
        #expect(found.extent == .complete)
    }
}
