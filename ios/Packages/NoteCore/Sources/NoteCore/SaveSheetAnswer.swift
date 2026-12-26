public struct SaveSheetFields: Sendable, Equatable {
    public let title: String
    public let drawer: NoteDrawer

    public init(title: String, drawer: NoteDrawer) {
        self.title = title
        self.drawer = drawer
    }
}

public enum SaveSheetAnswer: Sendable, Equatable {
    case save(SaveSheetFields)
    case delete
}

public enum SaveSheetOutcome: Sendable, Equatable {
    case unanswered
    case answered(SaveSheetAnswer)
}
