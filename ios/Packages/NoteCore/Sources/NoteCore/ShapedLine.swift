struct ShapedLine: Sendable, Equatable {
    enum Kind: Sendable, Hashable {
        case written(WrittenKind)
        case blank
    }

    let kind: Kind
    let range: Range<String.Index>
}

public enum WrittenKind: Sendable, Hashable {
    case heading
    case label
    case listItem
    case text
}
