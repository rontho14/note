import Foundation
import NoteCore
import NoteCoreTesting
import Testing

struct SearchResultsTests {
    @Test func theResultsKeepTheStoresOrder() {
        let newer = Note.sample("milk", modifiedAt: .milliseconds(2))
        let older = Note.sample("more milk", modifiedAt: .milliseconds(1))

        let results = SearchResults(read: [newer, older], words: ["milk"])

        #expect(results.asTyped.map(\.id) == [newer.id, older.id])
        #expect(results.extent == .complete)
    }

    @Test func theResultsSayWhenTheLimitCutThem() {
        let read = (0..<SearchResults.readLimit).map { Note.sample("milk \($0)") }

        let results = SearchResults(read: read, words: ["milk"])

        #expect(results.asTyped.map(\.id) == read.prefix(SearchResults.limit).map(\.id))
        #expect(results.extent == .cutAtTheLimit)
    }

    @Test func aResultCarriesItsNotesKindDateAndTitleOnOneLine() throws {
        let note = Note.sample(
            "buy milk", modifiedAt: .milliseconds(7), title: "Weekly\nshop", savedAt: .milliseconds(8))

        let result = try #require(
            SearchResults(read: [note], words: ["milk"]).asTyped.first)

        #expect(result.kind == .saved)
        #expect(result.modifiedAt == .milliseconds(7))
        #expect(result.line.under == .title("Weekly shop"))
        #expect(result.line.caret == "buy ".utf8.count)
    }

    @Test func aTitleShownAsTheLineIsNotShownAgainUnderIt() throws {
        let note = Note.sample("buy milk", title: "Groceries")

        let result = try #require(
            SearchResults(read: [note], words: ["groc"]).asTyped.first)

        #expect(result.kind == .draft)
        #expect(result.line.under == .nothing)
    }
}
