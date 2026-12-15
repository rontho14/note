public struct CloseWordList: Sendable, Equatable {
    public let words: [String]

    init(first: String, rest: [String]) {
        words = [first] + rest
    }
}
