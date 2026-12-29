public enum StoredNote: Sendable {
    case notYet
    case stored(Note, opened: Note)

    public var title: String? {
        if case .stored(let note, _) = self { note.title } else { nil }
    }

    public func storing(_ note: Note) -> StoredNote {
        switch self {
        case .notYet: .stored(note, opened: note)
        case .stored(_, let opened): .stored(note, opened: opened)
        }
    }
}
