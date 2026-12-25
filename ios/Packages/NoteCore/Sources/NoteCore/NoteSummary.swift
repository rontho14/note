public import Foundation

public struct NoteSummary: Sendable, Equatable, Identifiable {
    public enum Kind: Sendable, Equatable {
        case draft
        case saved(in: DrawerLabel)

        public init(isDraft: Bool, drawer: DrawerLabel) {
            self = isDraft ? .draft : .saved(in: drawer)
        }
    }

    public static let textStartLength = 200

    public let id: NoteID
    public let preview: String
    public let title: String?
    public let modifiedAt: Date
    public let kind: Kind

    public init(id: NoteID, textStart: String, title: String?, modifiedAt: Date, kind: Kind) {
        self.id = id
        self.preview = Self.oneLine(textStart)
        self.title = title.map(Self.oneLine)
        self.modifiedAt = modifiedAt
        self.kind = kind
    }

    static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).joined(separator: " ")
    }
}
