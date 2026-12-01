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

        #expect(
            page(text).rows.compactMap(\.line).map(\.parts) == [
                [.words(text.range(of: "Groceries:")!)], [.words(text.range(of: "milk")!)],
            ])
    }

    @Test func aSourceMatchesOnlyTheSameTextByteForByteUnderTheSameTitle() {
        let source = PageSource(text: "Café", title: "Trip")

        #expect(source.matches(PageSource(text: "Café", title: "Trip")))
        #expect(
            !source.matches(PageSource(text: "Cafe\u{301}", title: "Trip")), "the same letters, normalized otherwise")
        #expect(!source.matches(PageSource(text: "Café", title: "Holiday")))
        #expect(!source.matches(PageSource(text: "Café", title: nil)))
    }

    @Test func anAddressOverTwoLinesIsUnderlinedOnBothAndOpensOnePlace() {
        let text = "Office:\n1 Infinite Loop\nCupertino, CA 95014"
        let maps = URL(string: "https://maps.apple.com/?q=1%20Infinite%20Loop%0ACupertino,%20CA%2095014")!

        #expect(
            page(text).rows.compactMap(\.line).map(\.parts) == [
                [.words(text.range(of: "Office:")!)],
                [.item(text.range(of: "1 Infinite Loop")!, maps)],
                [.item(text.range(of: "Cupertino, CA 95014")!, maps)],
            ])
    }

    @Test func aLineIsItsWordsAroundTheItemsInIt() {
        let text = "Read https://example.com tonight"

        #expect(
            page(text).rows.compactMap(\.line).first?.parts == [
                .words(text.range(of: "Read ")!),
                .item(text.range(of: "https://example.com")!, URL(string: "https://example.com")!),
                .words(text.range(of: " tonight")!),
            ])
    }

    @Test(arguments: [("Ideas", 0), ("A paragraph", 1), ("\nmilk", 1), ("milk", 3), ("eggs", 4)])
    func theCaretIsInTheRowOfItsLine(before: String, row: Int) {
        let text = "Ideas\nA paragraph under the heading, long enough to be one.\n\nmilk\neggs\nbread"
        let caret = text.range(of: before)!.lowerBound

        #expect(page(text).row(at: caret) == row)
    }

    @Test func aCaretOnScreenInViewStaysAndOneOffScreenMovesToTheFirstLineShown() {
        let text = "One line of text.\n\nsecond line of text\nthird line of text"
        let page = page(text)
        let caret = text.range(of: "third")!.upperBound

        #expect(page.caret(caret, afterShowing: 2..<4) == caret)
        #expect(page.caret(caret, afterShowing: 0..<2) == text.startIndex)
        #expect(page.caret(caret, afterShowing: 1..<3) == text.range(of: "second")!.lowerBound)
        #expect(page.caret(caret, afterShowing: 0..<0) == caret, "view showed no rows, so it gives write no place")
    }

    private func page(_ text: String) -> Page {
        Page(PageSource(text: text, title: nil))
    }
}

extension Page.Row {
    fileprivate var line: Page.Line? {
        if case .line(let line) = self { line } else { nil }
    }

    /// The row's kind, or `gap`, with its parts left out, so a test can spell the rows it expects.
    fileprivate var kindOrGap: String {
        switch self {
        case .line(let line): "\(line.kind)"
        case .gap: "gap"
        }
    }
}
