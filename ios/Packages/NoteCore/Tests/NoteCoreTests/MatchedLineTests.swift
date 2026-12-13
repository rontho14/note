import NoteCore
import Testing

struct MatchedLineTests {
    @Test func theLineIsTheTextsFirstLineWithAMatch() {
        let line = MatchedLine(text: "Shopping\nMilk and bread\nMore milk", title: "List", words: ["milk"])

        #expect(line.shown == "Milk and bread")
        #expect(line.tintedText == ["Milk"])
        #expect(line.under == .title("List"))
    }

    @Test func everyMatchOnTheLineIsTinted() {
        let line = MatchedLine(text: "red, red wine and a redder one", title: nil, words: ["red"])

        #expect(line.tintedText == ["red", "red", "red"])
    }

    @Test func aMatchTintsWhatTheWordMatchedAndEachWordItsLongestMatch() {
        let line = MatchedLine(text: "Ana and Andrea", title: nil, words: ["an", "ana"])

        #expect(line.tintedText == ["Ana", "an", "An"])
    }

    @Test func aWordMatchesOnlyFromItsStart() {
        let line = MatchedLine(text: "Oscar\nscarf on the car", title: nil, words: ["car"])

        #expect(line.shown == "scarf on the car")
        #expect(line.tintedText == ["car"])
    }

    @Test(arguments: [
        ("Amanhã no CAFÉ", ["cafe"], ["CAFÉ"]),
        ("cafe\u{301} da esquina", ["cafe"], ["cafe\u{301}"]),
        ("Hauptstraße 5", ["hauptstraße"], ["Hauptstraße"]),
        ("the \u{FB01}nal o\u{FB00}er", ["\u{FB01}n", "o\u{FB00}"], ["\u{FB01}n", "o\u{FB00}"]),
        ("e-mail Marta's", ["mail", "s"], ["mail", "s"]),
    ])
    func wordsFoldAsTheIndexFoldsThem(text: String, words: [String], tinted: [String]) {
        #expect(MatchedLine(text: text, title: nil, words: words).tintedText == tinted)
    }

    @Test func aLongLineIsCutBeforeItsFirstMatch() {
        let text = "Notes from the conference about distributed systems, consensus and caches"

        let line = MatchedLine(text: text, title: nil, words: ["consensus"])

        #expect(line.shown == "…consensus and caches")
        #expect(line.tintedText == ["consensus"])
    }

    @Test func aFirstMatchWithinTheLeadKeepsTheLineWhole() {
        let text = "A short lead to the match"

        #expect(MatchedLine(text: text, title: nil, words: ["match"]).shown == text)
    }

    @Test func aLinesLeadingWhitespaceIsNotShown() {
        #expect(MatchedLine(text: "list\n    - milk", title: nil, words: ["milk"]).shown == "- milk")
    }

    @Test func theCaretIsAtTheFirstMatchAsAUTF8OffsetIntoTheText() {
        let text = "🍇 grapes\nAçaí and açaí"

        #expect(MatchedLine(text: text, title: nil, words: ["acai"]).caret == "🍇 grapes\n".utf8.count)
    }

    @Test func linesBreakAtEveryKindOfLineBreak() {
        #expect(MatchedLine(text: "one\r\ntwo", title: nil, words: ["two"]).shown == "two")
    }

    @Test func aMatchOnlyInTheTitleShowsTheTitleWithTheCaretAtTheStartOfTheText() {
        let line = MatchedLine(text: "Milk, eggs and bread", title: "Weekly\nGroceries", words: ["groc"])

        #expect(line.shown == "Weekly Groceries")
        #expect(line.tintedText == ["Groc"])
        #expect(line.under == .nothing)
        #expect(line.caret == 0)
    }

    /// The index folds these letters one way and `MatchedLine` another, so it finds no line to show.
    @Test(arguments: [("5 µg of it\nnext", "μg"), ("Άλφα\nnext", "άλφα")])
    func aLetterTheIndexFoldsAnotherWayShowsTheFirstLineUntinted(text: String, word: String) {
        let line = MatchedLine(text: text, title: nil, words: [word])

        #expect(line.place == .firstLine)
        #expect(line.shown == text.split(separator: "\n")[0])
        #expect(line.caret == 0)
    }

    @Test func theFirstLineShownUntintedIsTheFirstWithACharacterThatIsntWhitespaceFromThatCharacter() {
        let line = MatchedLine(text: " \n\t  5 µg of it", title: nil, words: ["μg"])

        #expect(line.place == .firstLine)
        #expect(line.shown == "5 µg of it")
    }
}

extension MatchedLine {
    /// The text of each tinted range, in order, or nil for the untinted first line.
    fileprivate var tintedText: [String]? {
        guard case .matched(let tinted) = place else {
            return nil
        }
        return tinted.map { String(shown[$0]) }
    }
}
