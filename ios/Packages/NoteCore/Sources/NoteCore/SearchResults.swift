/// What one search gave: nothing to search for, since what was typed holds no word as the index splits words, no note
/// found as typed or by close words, or the notes found.
public enum SearchOutcome: Sendable, Equatable {
    case noWords
    case noMatch
    case found(SearchResults)

    /// The outcome of reading `read`, the notes found by `terms`, newest first and at most `SearchResults.readLimit` of
    /// them: no match when it holds none, so `SearchResults` always holds a note.
    public init(read: [Note], terms: [SearchTerm]) {
        self = read.isEmpty ? .noMatch : .found(SearchResults(read: read, terms: terms))
    }
}

/// The results of one search, as the notes screen lists them.
public struct SearchResults: Sendable, Equatable {
    /// How many notes one search returns at most: the newest that match. A one-letter query would otherwise read every
    /// note on each keystroke, and an older note past the limit is found by typing more.
    public static let limit = 200
    /// How many notes a search reads: one past the limit, so the results know whether the limit cut them.
    public static let readLimit = limit + 1

    /// Whether a search returned every note that matches, or the limit cut them.
    public enum Extent: Sendable, Equatable {
        case complete
        case cutAtTheLimit
    }

    /// How the notes were found: by the words as typed, or by the close words a misspelled word became, which the list
    /// heads `close match`.
    public enum Match: Sendable, Equatable {
        case asTyped
        case close
    }

    /// The notes found, newest first.
    public let found: [SearchResult]
    public let match: Match
    public let extent: Extent

    /// The results for `read`, which `SearchOutcome(read:terms:)` has checked holds a note. They are close matches when
    /// a term stands for close words. A note past the limit only says the limit cut the results.
    init(read: [Note], terms: [SearchTerm]) {
        found = read.prefix(Self.limit).map { SearchResult(note: $0, terms: terms) }
        match =
            terms.contains {
                switch $0 {
                case .prefix: false
                case .anyOf: true
                }
            } ? .close : .asTyped
        extent = read.count > Self.limit ? .cutAtTheLimit : .complete
    }
}
