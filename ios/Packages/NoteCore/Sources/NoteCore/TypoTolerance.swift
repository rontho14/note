/// Which indexed words a misspelled search word is close to. A word is compared whole, as typed: a half-typed
/// misspelling waits until more of it is typed. Lengths and edits count Unicode scalars, as SQLite's `length()` counts
/// the characters of a word in the index's word list.
public enum TypoTolerance {
    /// The longest word that gets no correction: a short word is too close to too many others.
    public static let noCorrectionLength = 3
    /// The longest word that allows one edit. A longer word allows two.
    public static let oneEditLength = 7
    /// How many close words one misspelled word becomes at most, the closest first.
    public static let closeWordLimit = 20

    /// Whether `word` can be corrected: not up to `noCorrectionLength` letters, within one edit up to `oneEditLength`,
    /// and within two past it.
    public static func correction(for word: String) -> Correction {
        switch word.unicodeScalars.count {
        case ...noCorrectionLength: .noCorrection
        case ...oneEditLength: .correctable(MisspelledWord(word: word, edits: 1))
        default: .correctable(MisspelledWord(word: word, edits: 2))
        }
    }

    /// Whether a word can be corrected, and if so, how.
    public enum Correction: Sendable, Equatable {
        case noCorrection
        case correctable(MisspelledWord)
    }

    /// A word that matched nothing, and the edits it may be from a close word.
    public struct MisspelledWord: Sendable, Equatable {
        let word: String
        let edits: Int

        /// The lengths a close word can have, in Unicode scalars, which is as far as the store needs to read the word
        /// list.
        public var closeLengths: ClosedRange<Int> {
            let length = word.unicodeScalars.count
            return (length - edits)...(length + edits)
        }

        /// What the word becomes among `candidates`: the words within `edits` of it and not the word itself, the
        /// closest first, then in alphabetical order, and at most `closeWordLimit` of them, or no close word when none
        /// is that close.
        public func closeWords(among candidates: [String]) -> CloseWords {
            let typed = Array(word.unicodeScalars)
            let close =
                candidates
                .filter { $0 != word }
                .map { (word: $0, distance: TypoTolerance.distance(typed, Array($0.unicodeScalars))) }
                .filter { $0.distance <= edits }
                .sorted { ($0.distance, $0.word) < ($1.distance, $1.word) }
                .prefix(closeWordLimit)
                .map(\.word)
            return close.isEmpty ? .noCloseWord : .found(.anyOf(close))
        }
    }

    /// What a misspelled word becomes: no close word, so the search finds nothing, or the term that matches any of its
    /// close words.
    public enum CloseWords: Sendable, Equatable {
        case noCloseWord
        case found(SearchTerm)
    }

    /// How many edits turn `a` into `b`: a letter added, removed or changed, or two neighbors swapped, with no letter
    /// edited twice. That is Damerau's distance, restricted.
    static func distance(_ a: [Unicode.Scalar], _ b: [Unicode.Scalar]) -> Int {
        guard !a.isEmpty, !b.isEmpty else {
            return max(a.count, b.count)
        }
        var rows = [Array(0...b.count)]
        for i in 1...a.count {
            var row = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                let changed = a[i - 1] == b[j - 1] ? 0 : 1
                row[j] = min(rows[i - 1][j] + 1, row[j - 1] + 1, rows[i - 1][j - 1] + changed)
                if i > 1, j > 1, a[i - 1] == b[j - 2], a[i - 2] == b[j - 1] {
                    row[j] = min(row[j], rows[i - 2][j - 2] + 1)
                }
            }
            rows.append(row)
        }
        return rows[a.count][b.count]
    }
}
