import Foundation
import NoteCoreTesting
import Testing

@testable import NoteCore

struct SearchResultsTests {
    @Test func theResultsKeepTheStoresOrder() throws {
        let newer = Note.sample("milk", modifiedAt: .milliseconds(2))
        let older = Note.sample("more milk", modifiedAt: .milliseconds(1))

        let results = try SearchOutcome(readFromUnsorted: [newer, older], terms: [.prefix("milk")]).results()

        #expect(results.found.map(\.id) == [newer.id, older.id])
        #expect(results.extent == .complete)
    }

    @Test(arguments: [SearchTerm.prefix("milk"), .anyOf(CloseWordList(first: "milk", rest: []))])
    func readingNoNoteIsNoMatch(term: SearchTerm) {
        #expect(SearchOutcome(readFromUnsorted: [], terms: [term]) == .noMatch)
    }

    @Test func notesFoundByTheWordsAsTypedAreFoundAsTyped() throws {
        let results = try SearchOutcome(
            readFromUnsorted: [.sample("buy milk")], terms: [.prefix("buy"), .prefix("mil")]
        ).results()

        #expect(results.match == .asTyped)
    }

    @Test func notesFoundByAMisspelledWordsCloseWordsAreCloseMatchesTintingThoseWords() throws {
        let note = Note.sample("see you tomorrow")

        let results = try SearchOutcome(
            readFromUnsorted: [note], terms: [.prefix("see"), .anyOf(CloseWordList(first: "tomorrow", rest: []))]
        ).results()

        #expect(results.match == .close)
        let result = try #require(results.found.first)
        #expect(
            result.line.place
                == .matched(tinted: [result.line.shown.range(of: "see")!, result.line.shown.range(of: "tomorrow")!]))
    }

    @Test func theResultsSayWhenTheLimitCutThem() throws {
        let read = (0..<SearchResults.readLimit).map { Note.sample("milk \($0)") }

        let results = try SearchOutcome(readFromUnsorted: read, terms: [.prefix("milk")]).results()

        #expect(results.found.map(\.id) == read.prefix(SearchResults.limit).map(\.id))
        #expect(results.extent == .cutAtTheLimit)
    }

    @Test func aResultCarriesItsNotesKindDateAndTitleOnOneLine() throws {
        let note = Note.sample(
            "buy milk", modifiedAt: .milliseconds(7), title: "Weekly\nshop", saveState: .saved(at: .milliseconds(8)))

        let result = try #require(
            SearchOutcome(readFromUnsorted: [note], terms: [.prefix("milk")]).results().found.first)

        #expect(result.kind == .saved(in: .unsorted))
        #expect(result.modifiedAt == .milliseconds(7))
        #expect(result.line.under == .title("Weekly shop"))
        #expect(result.line.caret == "buy ".utf8.count)
    }

    @Test func aTitleShownAsTheLineIsNotShownAgainUnderIt() throws {
        let note = Note.sample("buy milk", title: "Groceries")

        let result = try #require(
            SearchOutcome(readFromUnsorted: [note], terms: [.prefix("groc")]).results().found.first)

        #expect(result.kind == .draft)
        #expect(result.line.under == .nothing)
    }
}
