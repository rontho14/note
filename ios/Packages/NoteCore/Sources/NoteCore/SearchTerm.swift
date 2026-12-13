/// One word of a search as the index matches it, each word folded as the index folds it.
public enum SearchTerm: Sendable, Equatable {
    /// A word that starts with this one, as typed.
    case prefix(String)
    /// Any one of these whole words, the close words `MisspelledWord.closeWords(among:)` found for a misspelled word.
    /// It is never empty.
    case anyOf([String])
}
