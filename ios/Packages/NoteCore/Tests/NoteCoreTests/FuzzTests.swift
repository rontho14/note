import Foundation
import NoteCoreTesting
import Testing

@testable import NoteCore

struct FuzzTests {
    @Test func everyLineAndItsBreakGiveBackTheTextByteForByte() async throws {
        try await Fuzz.run(usualIterations: 2_000) { random in
            let text = random.text()
            let lines = ShapeRules.lines(of: text)

            var rebuilt = ""
            for (line, next) in zip(lines, lines.dropFirst()) {
                let lineBreak = text[line.range.upperBound..<next.range.lowerBound]
                try #require(lineBreak.count == 1 && lineBreak.allSatisfy(\.isNewline), "\(text.debugDescription)")
                rebuilt += text[line.range] + lineBreak
            }
            rebuilt += lines.last.map { text[$0.range] } ?? ""
            try #require(lines.first?.range.lowerBound == text.startIndex)
            try #require(lines.last?.range.upperBound == text.endIndex)
            try #require(rebuilt.utf8.elementsEqual(text.utf8), "\(text.debugDescription)")
        }
    }

    @Test func thePartsOfAPagesLinesAreTheLinesByteForByte() async throws {
        try await Fuzz.run(usualIterations: 500) { random in
            let text = random.text()
            for case .line(let line) in Page(text: text, title: nil).rows {
                let parts = line.parts.map { part in
                    switch part {
                    case .words(let range), .item(let range, _): String(text[range])
                    }
                }
                try #require(parts.joined().utf8.elementsEqual(text[line.range].utf8), "\(text.debugDescription)")
            }
        }
    }

    @Test func storingKeepsTheTextOnScreenAndItsCaretWhateverTheClockSays() async throws {
        try await Fuzz.run(usualIterations: 2_000) { random in
            let stored = random.note()
            let text = Bool.random(using: &random) ? stored.text : random.writtenText()
            let caret = random.index(in: text)

            let change = TextChange(
                storing: .typed(text, caret: caret), over: .stored(stored, opened: stored), now: random.date(),
                newID: NoteID(rawValue: UUID()))

            let kept = try #require(change.noteLeft(over: stored))
            try #require(kept.text.utf8.elementsEqual(text.utf8), "\(text.debugDescription)")
            try #require(kept.cursorIndex == caret, "\(text.debugDescription)")
        }
    }

    @Test func leavingKeepsTheTextOnScreenWhateverTheClockSaysAndTheSheetAnswers() async throws {
        try await Fuzz.run(usualIterations: 2_000) { random in
            let stored = random.note()
            let text = Bool.random(using: &random) ? stored.text : random.writtenText()
            let answers: [SaveSheetOutcome] = [
                .unanswered, .answered(.delete),
                .answered(.save(SaveSheetFields(title: random.text(), drawer: .unsorted))),
            ]

            let leaving = LeavingWrite(
                .typed(text, caret: random.index(in: text)), over: .stored(stored, opened: stored),
                answer: try #require(answers.randomElement(using: &random)), now: random.date())

            if case .apply(let change) = leaving {
                let kept = try #require(change.noteLeft(over: stored))
                try #require(kept.text.utf8.elementsEqual(text.utf8), "\(text.debugDescription)")
            }
        }
    }

    @Test func aMatchedLineTintsWhatTheCaretPointsAt() async throws {
        try await Fuzz.run(usualIterations: 2_000) { random in
            let text = random.writtenText()
            let words = ["a", "word", "gro", "e", "stra", "ﬁ", "한", "नम", "5"]
            let word = try #require(words.randomElement(using: &random))

            let line = MatchedLine(text: text, title: nil, terms: [.prefix(word), .prefix("written")])

            if case .matched(let tinted) = line.place {
                let first = try #require(tinted.first)
                let fromTheCaret = Note.sample(text, cursor: line.caret)
                try #require(
                    text[fromTheCaret.cursorIndex...].utf8.starts(with: line.shown[first].utf8),
                    "\(word) in \(text.debugDescription)")
                try #require(zip(tinted, tinted.dropFirst()).allSatisfy { $0.upperBound <= $1.lowerBound })
            }
        }
    }

    @Test func aWordWithOneTypoFindsTheWordItWasMeantToBe() async throws {
        try await Fuzz.run(usualIterations: 2_000) { random in
            let word = try #require(["garden", "tomorrow", "a\u{301}bcde", "日本語日本語"].randomElement(using: &random))
            let mistyped = random.mistyping(word)

            guard mistyped != word, case .correctable(let misspelled) = TypoTolerance.correction(for: mistyped) else {
                return
            }
            try #require(misspelled.closeLengths.contains(word.unicodeScalars.count), "\(mistyped) for \(word)")
            guard case .found(let close) = misspelled.closeWords(among: ["unrelated", word]) else {
                throw NotFound(word: word, mistyped: mistyped)
            }
            try #require(close.words == [word], "\(mistyped) for \(word)")
        }
    }

    private struct NotFound: Error {
        let word: String
        let mistyped: String
    }
}

extension TextChange {
    fileprivate func noteLeft(over stored: Note) -> Note? {
        switch self {
        case .nothing: stored
        case .start(let note), .store(let note), .save(let note), .file(let note, in: _), .trash(let note): note
        case .delete: nil
        }
    }
}

extension SeededRandom {
    fileprivate mutating func mistyping(_ word: String) -> String {
        var letters = Array(word.unicodeScalars)
        let place = Int.random(in: 0..<(letters.count - 1), using: &self)
        switch Int.random(in: 0..<4, using: &self) {
        case 0: letters.remove(at: place)
        case 1: letters.insert("x", at: place)
        case 2: letters[place] = "x"
        default: letters.swapAt(place, place + 1)
        }
        return String(String.UnicodeScalarView(letters))
    }
}
