public enum TypoTolerance {
    public static let noCorrectionLength = 3
    public static let oneEditLength = 7
    public static let closeWordLimit = 20

    public static func correction(for word: String) -> Correction {
        switch word.unicodeScalars.count {
        case ...noCorrectionLength: .noCorrection
        case ...oneEditLength: .correctable(MisspelledWord(word: word, edits: 1))
        default: .correctable(MisspelledWord(word: word, edits: 2))
        }
    }

    public enum Correction: Sendable, Equatable {
        case noCorrection
        case correctable(MisspelledWord)
    }

    public struct MisspelledWord: Sendable, Equatable {
        let word: String
        let edits: Int

        public var closeLengths: ClosedRange<Int> {
            let length = word.unicodeScalars.count
            return (length - edits)...(length + edits)
        }

        public func closeWords(among candidates: [String]) -> CloseWords {
            let typed = Array(word.unicodeScalars)
            let close =
                candidates
                .filter { $0 != word }
                .map { (word: $0, distance: TypoTolerance.restrictedDamerauDistance(typed, Array($0.unicodeScalars))) }
                .filter { $0.distance <= edits }
                .sorted { ($0.distance, $0.word) < ($1.distance, $1.word) }
                .prefix(closeWordLimit)
                .map(\.word)
            guard let first = close.first else {
                return .noCloseWord
            }
            return .found(CloseWordList(first: first, rest: Array(close.dropFirst())))
        }
    }

    public enum CloseWords: Sendable, Equatable {
        case noCloseWord
        case found(CloseWordList)
    }

    static func restrictedDamerauDistance(_ a: [Unicode.Scalar], _ b: [Unicode.Scalar]) -> Int {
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
