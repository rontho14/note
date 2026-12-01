import Foundation
import NoteCore
import Testing

struct PageTests {
    @Test func aRunOfBlankLinesBecomesOneGapAndAHeadingsOwnSpaceStandsInForTheGapUnderIt() {
        let page = page("Ideas\n\n\nA paragraph long enough to be read as one, not as an item.\n \nmilk\neggs\nbread")

        #expect(page.rows.map(\.kindOrGap) == ["heading", "text", "gap", "listItem", "listItem", "listItem"])
    }

    @Test func blankLinesBeforeTheFirstLineAndAfterTheLastShowNoGap() {
        #expect(page("\n\nOne line of a note.\n\n").rows.map(\.kindOrGap) == ["text"])
    }

    @Test func eachRowIsItsLineWithoutTheBreak() {
        let text = "Groceries:\r\nmilk"
        let page = page(text)

        #expect(page.rows == [.line(.label, text.range(of: "Groceries:")!), .line(.listItem, text.range(of: "milk")!)])
    }

    @Test func aSourceMatchesOnlyTheSameTextByteForByteUnderTheSameTitle() {
        let source = PageSource(text: "Café", title: "Trip")

        #expect(source.matches(PageSource(text: "Café", title: "Trip")))
        #expect(
            !source.matches(PageSource(text: "Cafe\u{301}", title: "Trip")), "the same letters, normalized otherwise")
        #expect(!source.matches(PageSource(text: "Café", title: "Holiday")))
        #expect(!source.matches(PageSource(text: "Café", title: nil)))
    }

    private func page(_ text: String) -> Page {
        Page(PageSource(text: text, title: nil))
    }
}

extension Page.Row {
    /// The row's kind, or `gap`, with its range left out, so a test can spell the rows it expects.
    fileprivate var kindOrGap: String {
        switch self {
        case .line(let kind, _): "\(kind)"
        case .gap: "gap"
        }
    }
}
