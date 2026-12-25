public import Foundation

public struct FiledNote: Sendable {
    public let note: Note
    public let drawer: DrawerLabel

    public init(note: Note, drawer: DrawerLabel) {
        self.note = note
        self.drawer = drawer
    }
}

public struct SearchResult: Sendable, Equatable, Identifiable {
    public let id: NoteID
    public let kind: NoteSummary.Kind
    public let modifiedAt: Date
    public let line: MatchedLine

    init(_ filed: FiledNote, terms: [SearchTerm]) {
        let note = filed.note
        id = note.id
        kind = NoteSummary.Kind(isDraft: note.isDraft, drawer: filed.drawer)
        modifiedAt = note.modifiedAt
        line = MatchedLine(text: note.text, title: note.title, terms: terms)
    }
}
