public enum SearchOutcome: Sendable, Equatable {
    case noWords
    case noMatch
    case found(SearchResults)

    public init(read: [FiledNote], terms: [SearchTerm]) {
        self = read.isEmpty ? .noMatch : .found(SearchResults(read: read, terms: terms))
    }
}

public struct SearchResults: Sendable, Equatable {
    public static let limit = 200
    public static let readLimit = limit + 1

    public enum Extent: Sendable, Equatable {
        case complete
        case cutAtTheLimit
    }

    public enum Match: Sendable, Equatable {
        case asTyped
        case close
    }

    public let found: [SearchResult]
    public let match: Match
    public let extent: Extent

    init(read: [FiledNote], terms: [SearchTerm]) {
        found = read.prefix(Self.limit).map { SearchResult($0, terms: terms) }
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
