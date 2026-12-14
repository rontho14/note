public import Foundation

public struct SearchResult: Sendable, Equatable, Identifiable {
    public let id: NoteID
    public let kind: NoteSummary.Kind
    public let modifiedAt: Date
    public let line: MatchedLine

    init(note: Note, terms: [SearchTerm]) {
        id = note.id
        kind = NoteSummary.Kind(isDraft: note.isDraft)
        modifiedAt = note.modifiedAt
        line = MatchedLine(text: note.text, title: note.title, terms: terms)
    }
}
