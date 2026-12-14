public enum SaveSheetAnswer: Sendable, Equatable {
    case save(title: String)
    case delete
}

public enum SaveSheetOutcome: Sendable, Equatable {
    case unanswered
    case answered(SaveSheetAnswer)
}
