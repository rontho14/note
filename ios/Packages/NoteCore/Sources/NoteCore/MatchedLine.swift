import Foundation

public struct MatchedLine: Sendable, Equatable {
    public enum Place: Sendable, Equatable {
        case matched(tinted: [Range<String.Index>])
        case firstLine
    }

    public enum Under: Sendable, Equatable {
        case title(String)
        case nothing
    }

    public static let leadLength = 20

    public let shown: String
    public let place: Place
    public let under: Under
    public let caret: Int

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

    private static func start(of line: Substring) -> String.Index {
        line.firstIndex { !$0.isWhitespace } ?? line.startIndex
    }

    private init(shown: String, place: Place, under: Under, caret: Int) {
        self.shown = shown
        self.place = place
        self.under = under
        self.caret = caret
    }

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

    private static func matchEnd(of term: SearchTerm, in word: Substring) -> String.Index? {
        switch term {
        case .prefix(let searched):
            prefixEnd(of: searched, in: word)
        case .anyOf(let closeWords):
            closeWords.words.contains(word.map(folded).joined()) ? word.endIndex : nil
        }
    }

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

    private static func isWordCharacter(_ character: Character) -> Bool {
        switch character.unicodeScalars.first?.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber,
            .letterNumber, .otherNumber, .privateUse:
            true
        default:
            false
        }
    }

    private static func folded(_ character: Character) -> String {
        let decomposed = String(character).lowercased().decomposedStringWithCanonicalMapping.unicodeScalars
        return String(String.UnicodeScalarView(decomposed.filter { $0.properties.generalCategory != .nonspacingMark }))
            .precomposedStringWithCanonicalMapping
    }
}
