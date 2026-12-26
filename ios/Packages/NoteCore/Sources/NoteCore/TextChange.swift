public import Foundation

public enum TextChange: Sendable {
    case nothing
    case store(Note)
    case save(Note)
    case file(Note, in: NoteDrawer)
    case delete(NoteID)
    case trash(Note)

    public init(storing screen: TextOnScreen, over stored: StoredNote, now: Date, newID: NoteID) {
        switch (screen, stored) {
        case (.erased(let lastText), _):
            self.init(erasing: lastText, over: stored, now: now)
        case (.typed(let text, let caret), .notYet):
            var note = Note(id: newID, text: text, cursor: 0, createdAt: now, modifiedAt: now)
            note.cursorIndex = caret
            self = .store(note)
        case (.typed(let text, let caret), .stored(let stored)):
            let note = stored.edited(text: text, caret: caret, now: now)
            self = note.hasSameText(as: stored) && note.cursor == stored.cursor ? .nothing : .store(note)
        }
    }

    init(erasing lastText: String, over stored: StoredNote, now: Date) {
        guard case .stored(let stored) = stored else {
            self = .nothing
            return
        }
        self =
            stored.isDraft
            ? .delete(stored.id)
            : .trash(stored.edited(text: lastText, caret: lastText.endIndex, now: now).trashed(now: now))
    }
}
