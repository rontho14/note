import Testing

@testable import NoteCore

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
}
