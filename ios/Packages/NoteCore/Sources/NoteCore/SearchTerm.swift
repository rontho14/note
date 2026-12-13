/// One word of a search as the index matches it, each word folded as the index folds it.
public enum SearchTerm: Sendable, Equatable {
    /// A word that starts with this one, as typed.
    case prefix(String)
    /// Any one of these whole words, the close words a misspelled word became, which `MisspelledWord.closeWords(among:)`
    /// builds only when there is one.
    case anyOf([String])
}
