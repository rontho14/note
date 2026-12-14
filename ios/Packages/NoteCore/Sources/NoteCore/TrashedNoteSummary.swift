public import Foundation

public struct TrashedNoteSummary: Sendable, Equatable, Identifiable {
    public let summary: NoteSummary
    public let trashedAt: Date

    public init(summary: NoteSummary, trashedAt: Date) {
        self.summary = summary
        self.trashedAt = trashedAt
    }

    public var id: NoteID {
        summary.id
    }
}
