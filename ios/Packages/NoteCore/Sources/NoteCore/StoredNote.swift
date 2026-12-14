public enum StoredNote: Sendable {
    case notYet
    case stored(Note)

    public var title: String? {
        if case .stored(let note) = self { note.title } else { nil }
    }
}
