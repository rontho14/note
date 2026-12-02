/// One line of a note's text, and the kind of line its shape makes it. The lines of a text, with the single line break
/// between each and the next, give back the text byte for byte.
public struct ShapedLine: Sendable, Equatable {
    public enum Kind: Sendable, Hashable {
        case written(WrittenKind)
        /// A line of nothing but whitespace.
        case blank
    }

    public let kind: Kind
    /// The line without its break.
    public let range: Range<String.Index>
}

/// What a line that isn't blank is drawn as.
public enum WrittenKind: Sendable, Hashable {
    case heading
    /// A line ending in a colon, which labels what follows.
    case label
    case listItem
    /// A line no rule claims, drawn as plain text.
    case text
}
