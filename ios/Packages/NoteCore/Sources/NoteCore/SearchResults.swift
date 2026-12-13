/// What one search gave: nothing to search for, since what was typed holds no word as the index splits words, or the
/// results.
public enum SearchOutcome: Sendable, Equatable {
    case noWords
    case found(SearchResults)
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

    /// The notes that match as typed, newest first.
    public let asTyped: [SearchResult]
    public let extent: Extent

    /// The results for `read`, the notes that match as typed, newest first and at most `readLimit` of them, `words`
    /// being the query's words as the index folded them. A note past the limit only says the limit cut the results.
    public init(read: [Note], words: [String]) {
        asTyped = read.prefix(Self.limit).map { SearchResult(note: $0, words: words) }
        extent = read.count > Self.limit ? .cutAtTheLimit : .complete
    }
}
