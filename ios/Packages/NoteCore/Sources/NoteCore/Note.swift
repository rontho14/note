public import Foundation

public struct NoteID: Hashable, Sendable {
    public let rawValue: UUID

    public init(rawValue: UUID) {
        self.rawValue = rawValue
    }
}

public struct Note: Sendable {
    public let id: NoteID
    public var text: String
    public var cursor: Int
    public let createdAt: Date
    public var modifiedAt: Date
    public var title: String?
    public var savedAt: Date?
    public var trashedAt: Date?

    public init(
        id: NoteID, text: String, cursor: Int, createdAt: Date, modifiedAt: Date, title: String? = nil,
        savedAt: Date? = nil, trashedAt: Date? = nil
    ) {
        self.id = id
        self.text = text
        self.cursor = cursor
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.title = title
        self.savedAt = savedAt
        self.trashedAt = trashedAt
    }

    public static func isEmpty(_ text: String) -> Bool {
        text.allSatisfy(\.isWhitespace)
    }

    public var isEmpty: Bool {
        Note.isEmpty(text)
    }

    public var isDraft: Bool {
        savedAt == nil
    }

    public var hasUnsavedEdits: Bool {
        savedAt.map { modifiedAt > $0 } ?? true
    }

    public func saved(now: Date) -> Note {
        var note = self
        note.savedAt = now
        return note
    }

    public func saved(title: String, now: Date) -> Note {
        var note = saved(now: now)
        note.title = Note.title(typed: title)
        return note
    }

    public static func title(typed: String) -> String? {
        isEmpty(typed) ? nil : typed
    }

    func edited(text: String, caret: String.Index, now: Date) -> Note {
        var note = self
        note.text = text
        note.cursorIndex = caret
        if !note.hasSameText(as: self) {
            note.modifiedAt = now
        }
        return note
    }

    func hasSameText(as other: Note) -> Bool {
        text.utf8.elementsEqual(other.text.utf8)
    }

    public func trashed(now: Date) -> Note {
        var note = self
        note.trashedAt = now
        return note
    }

    public var cursorIndex: String.Index {
        get {
            index(atUTF8Offset: cursor)
        }
        set {
            cursor = text.utf8.distance(from: text.startIndex, to: newValue)
        }
    }

    public func index(atUTF8Offset offset: Int) -> String.Index {
        var index = text.utf8.index(text.startIndex, offsetBy: min(max(offset, 0), text.utf8.count))
        while String.Index(index, within: text) == nil {
            index = text.utf8.index(before: index)
        }
        return index
    }
}
