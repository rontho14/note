import NoteCore
import NoteCoreTesting
import Testing

@testable import NoteUI

struct SearchResultRowTests {
    @Test func aResultIsSpokenAsItsLineThenItsTitle() throws {
        let note = Note.sample("buy milk", title: "Shop")

        let result = try #require(
            try SearchOutcome(readFromUnsorted: [note], terms: [.prefix("milk")]).results().found.first)

        #expect(result.spoken == "buy milk, Shop")
    }

    @Test func aTitleShownAsTheLineIsSpokenOnce() throws {
        let note = Note.sample("buy milk", title: "Groceries")

        let result = try #require(
            try SearchOutcome(readFromUnsorted: [note], terms: [.prefix("groc")]).results().found.first)

        #expect(result.spoken == "Groceries")
    }
}
