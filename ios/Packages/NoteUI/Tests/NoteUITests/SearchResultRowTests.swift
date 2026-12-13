import NoteCore
import NoteCoreTesting
import Testing

@testable import NoteUI

struct SearchResultRowTests {
    @Test func aResultIsSpokenAsItsLineThenItsTitle() throws {
        let note = Note.sample("buy milk", title: "Shop")

        let result = try #require(SearchResults(read: [note], words: ["milk"]).asTyped.first)

        #expect(result.spoken == "buy milk, Shop")
    }

    @Test func aTitleShownAsTheLineIsSpokenOnce() throws {
        let note = Note.sample("buy milk", title: "Groceries")

        let result = try #require(SearchResults(read: [note], words: ["groc"]).asTyped.first)

        #expect(result.spoken == "Groceries")
    }
}
