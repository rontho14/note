public import Foundation

public struct NoteID: Hashable, Sendable {
    public let rawValue: UUID

    public init(rawValue: UUID) {
        self.rawValue = rawValue
    }
}

public enum SaveState: Sendable, Equatable {
    case draft
    case saved(at: Date)
}

public enum TrashState: Sendable, Equatable {
    case outside
    case trashed(at: Date)
}

public struct Note: Sendable {
    public let id: NoteID
    public var text: String
    public var cursor: Int
    public let createdAt: Date
    public var modifiedAt: Date
    public var title: String?
    public var saveState: SaveState
    public var trashState: TrashState

    public init(
        id: NoteID, text: String, cursor: Int, createdAt: Date, modifiedAt: Date, title: String? = nil,
        saveState: SaveState = .draft, trashState: TrashState = .outside
    ) {
        self.id = id
        self.text = text
        self.cursor = cursor
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.title = title
        self.saveState = saveState
        self.trashState = trashState
    }

    public static func isEmpty(_ text: String) -> Bool {
        text.allSatisfy(\.isWhitespace)
    }

    public var isEmpty: Bool {
        Note.isEmpty(text)
    }

    public var isDraft: Bool {
        saveState == .draft
    }

    public var hasUnsavedEdits: Bool {
        switch saveState {
        case .draft: true
        case .saved(let at): modifiedAt > at
        }
    }

    public func saved(now: Date) -> Note {
        var note = self
        note.saveState = .saved(at: now)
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

    func edited(to screen: TextOnScreen, now: Date) -> Note {
        var note = self
        switch screen {
        case .typed(let text, let caret):
            note.text = text
            note.cursorIndex = caret
        case .erased(let lastText):
            note.text = lastText
            note.cursorIndex = lastText.endIndex
        }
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
        note.trashState = .trashed(at: now)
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
