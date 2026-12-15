public enum SearchTerm: Sendable, Equatable {
    case prefix(String)
    case anyOf(CloseWordList)
}
