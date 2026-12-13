import Foundation

/// The line a search result shows, with the matches on it to tint, what goes under it, and where the caret goes when
/// the result opens.
public struct MatchedLine: Sendable, Equatable {
    /// Whether the line shows its matches.
    public enum Place: Sendable, Equatable {
        /// The text's first line holding a match, or the title when only the title holds one, with every match on it
        /// as a range of `shown`.
        case matched(tinted: [Range<String.Index>])
        /// The text's first line that isn't only whitespace, untinted: the index matched the note on a letter this line
        /// folds another way.
        case firstLine
    }

    /// What a result shows under its line, beside the note's label.
    public enum Under: Sendable, Equatable {
        /// The note's title on one line, when the line isn't the title.
        case title(String)
        /// Nothing, when the note has no title or the line is its title.
        case nothing
    }

    /// How many characters may come before a line's first match. A line whose first match starts further in is shown
    /// from that match's word, after an ellipsis, so the match starts near the row's start.
    public static let leadLength = 20

    /// The line as the row draws it, from its first character that isn't whitespace, or from its first match's word
    /// after an ellipsis.
    public let shown: String
    public let place: Place
    public let under: Under
    /// Where the caret goes when the result opens, as a UTF-8 offset into the text: the line's first match, or the
    /// start of the text when the title or the first line is shown.
    public let caret: Int

    /// The line for the note with `text` and `title`, found by `terms`.
    public init(text: String, title: String?, terms: [SearchTerm]) {
        let title = title.map(NoteSummary.oneLine)
        let under = title.map(Under.title) ?? .nothing
        let lines = text.split(whereSeparator: \.isNewline)
        let firstMatches = lines.lazy.compactMap { line in Self.matches(of: terms, in: line).first.map { (line, $0) } }
        if let (line, first) = firstMatches.first {
            let start = Self.start(of: line)
            let shown =
                line.distance(from: start, to: first.lowerBound) > Self.leadLength
                ? "…" + line[first.lowerBound...] : String(line[start...])
            self.init(
                shown: shown, place: .matched(tinted: Self.matches(of: terms, in: shown[...])), under: under,
                caret: text.utf8.distance(from: text.startIndex, to: first.lowerBound))
        } else if let title, case let tinted = Self.matches(of: terms, in: title[...]), !tinted.isEmpty {
            self.init(shown: title, place: .matched(tinted: tinted), under: .nothing, caret: 0)
        } else {
            let firstLine = lines.first { $0.contains { !$0.isWhitespace } } ?? text[...]
            self.init(
                shown: String(firstLine[Self.start(of: firstLine)...]), place: .firstLine, under: under, caret: 0)
        }
    }

    /// Where `line` starts as shown: at its first character that isn't whitespace.
    private static func start(of line: Substring) -> String.Index {
        line.firstIndex { !$0.isWhitespace } ?? line.startIndex
    }

    private init(shown: String, place: Place, under: Under, caret: Int) {
        self.shown = shown
        self.place = place
        self.under = under
        self.caret = caret
    }

    /// Each word of `line` that one of `terms` matches, from its start through the end of the longest match.
    private static func matches(of terms: [SearchTerm], in line: Substring) -> [Range<String.Index>] {
        var matches: [Range<String.Index>] = []
        var index = line.startIndex
        while let start = line[index...].firstIndex(where: isWordCharacter) {
            let end = line[start...].firstIndex { !isWordCharacter($0) } ?? line.endIndex
            if let matched = terms.compactMap({ matchEnd(of: $0, in: line[start..<end]) }).max() {
                matches.append(start..<matched)
            }
            index = end
        }
        return matches
    }

    /// Where `term` ends in `word`: where its word does when `word`, folded, begins with it, or at the end of `word` when
    /// `word`, folded, is one of its close words.
    private static func matchEnd(of term: SearchTerm, in word: Substring) -> String.Index? {
        switch term {
        case .prefix(let searched):
            prefixEnd(of: searched, in: word)
        case .anyOf(let closeWords):
            closeWords.contains(word.map(folded).joined()) ? word.endIndex : nil
        }
    }

    /// Where `searched` ends in `word` when `word`, folded, begins with it.
    private static func prefixEnd(of searched: String, in word: Substring) -> String.Index? {
        var foldedSoFar = ""
        for index in word.indices {
            foldedSoFar += folded(word[index])
            if foldedSoFar.count >= searched.count {
                return foldedSoFar.hasPrefix(searched) ? word.index(after: index) : nil
            }
        }
        return nil
    }

    /// Whether `character` belongs to a word as the index's tokenizer, `unicode61`, splits words: a letter, a number or
    /// a private-use character, with whatever marks it carries. Everything else only separates words.
    private static func isWordCharacter(_ character: Character) -> Bool {
        switch character.unicodeScalars.first?.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber,
            .letterNumber, .otherNumber, .privateUse:
            true
        default:
            false
        }
    }

    /// `character` as the index folds it: lowercased, with its accents taken off. `ß` and ligatures such as `ﬁ` stay as
    /// they are, as they do in the index. A few letters fold another way there, such as `µ`, which the index makes `μ`.
    private static func folded(_ character: Character) -> String {
        let decomposed = String(character).lowercased().decomposedStringWithCanonicalMapping.unicodeScalars
        return String(String.UnicodeScalarView(decomposed.filter { $0.properties.generalCategory != .nonspacingMark }))
            .precomposedStringWithCanonicalMapping
    }
}
