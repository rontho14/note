import NoteCore
import Testing

struct ShapeRulesTests {
    @Test(arguments: [
        ("Groceries:\nmilk\neggs", [ShapedLine.Kind.written(.label), .written(.listItem), .written(.listItem)]),
        (
            "Ideas\n\nA paragraph long enough that nobody would read it as a heading or an item.",
            [.written(.heading), .blank, .written(.text)]
        ),
        ("Ideas", [.written(.text)]),
        ("milk\neggs\nbread", [.written(.listItem), .written(.listItem), .written(.listItem)]),
        ("milk\neggs", [.written(.text), .written(.text)]),
        (
            "Call mum.\n\nThen the bank, about the card that expired last week.",
            [.written(.text), .blank, .written(.text)]
        ),
        (
            "A long line that ends in a colon still labels what follows it:\nmilk",
            [.written(.label), .written(.listItem)]
        ),
        (
            "Packing:\nshirts\nA line far too long to be an item in the list above it.\nsocks",
            [.written(.label), .written(.listItem), .written(.text), .written(.text)]
        ),
        ("One two three four five six seven\n\nNext block.", [.written(.text), .blank, .written(.text)]),
        (
            "Lisbon trip\nFlight leaves Thursday at seven, so pack the night before.",
            [.written(.heading), .written(.text)]
        ),
        ("School term\nMonday:\nswimming", [.written(.heading), .written(.label), .written(.listItem)]),
        (
            "Errands\npost office\nstamps\nbank",
            [.written(.listItem), .written(.listItem), .written(.listItem), .written(.listItem)]
        ),
    ])
    func aLineGetsTheKindItsShapeGivesIt(text: String, kinds: [ShapedLine.Kind]) {
        #expect(ShapeRules.lines(of: text).map(\.kind) == kinds)
    }

    @Test func aLineOfOnlyWhitespaceIsBlankAndEndsABlock() {
        #expect(
            ShapeRules.lines(of: "Ideas\n \t\nMore words follow here, enough of them.").map(\.kind) == [
                .written(.heading), .blank, .written(.text),
            ])
    }

    @Test func everyLineAndItsBreakGiveBackTheTextByteForByte() {
        var random = SeededRandom(seed: 7)
        for _ in 0..<2_000 {
            let text = (0..<Int.random(in: 0...30, using: &random)).map { _ in
                Self.pieces.randomElement(using: &random) ?? ""
            }.joined()
            let lines = ShapeRules.lines(of: text)

            var rebuilt = ""
            for (line, next) in zip(lines, lines.dropFirst()) {
                let lineBreak = text[line.range.upperBound..<next.range.lowerBound]
                #expect(lineBreak.count == 1 && lineBreak.allSatisfy(\.isNewline), "\(text.debugDescription)")
                rebuilt += text[line.range] + lineBreak
            }
            rebuilt += lines.last.map { text[$0.range] } ?? ""
            #expect(lines.first?.range.lowerBound == text.startIndex)
            #expect(lines.last?.range.upperBound == text.endIndex)
            #expect(rebuilt.utf8.elementsEqual(text.utf8), "\(text.debugDescription)")
        }
    }

    private static let pieces = [
        "a", "word ", "Groceries", ":", ".", "  ", "\t", "\n", "\r\n", "\r", "\u{2028}", "\u{85}", "👩🏽‍💻", "e\u{301}",
        "\u{301}", "A sentence that runs long enough to be far past any short line. ",
    ]
}

/// A small deterministic generator, so a failing text can be found again from the seed.
private struct SeededRandom: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state
    }
}
