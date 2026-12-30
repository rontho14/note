public import Foundation

public enum TextChange: Sendable {
    case nothing
    case start(Note)
    case store(Note)
    case save(Note)
    case file(Note, in: NoteDrawer)
    case delete(NoteID)
    case trash(Note)

    public init(storing screen: TextOnScreen, over stored: StoredNote, now: Date, newID: NoteID) {
        switch (screen, stored) {
        case (.erased, _):
            self.init(erasing: stored, now: now)
        case (.typed(let text, let caret), .notYet):
            var note = Note(id: newID, text: text, cursor: 0, createdAt: now, modifiedAt: now)
            note.cursorIndex = caret
            self = .start(note)
        case (.typed, .stored(let stored, _)):
            let note = stored.edited(to: screen, now: now)
            self = note.hasSameText(as: stored) && note.cursor == stored.cursor ? .nothing : .store(note)
        }
    }

    init(erasing stored: StoredNote, now: Date) {
        switch stored {
        case .notYet: self = .nothing
        case .stored(let stored, let opened):
            self = stored.isDraft ? .delete(stored.id) : .trash(opened.trashed(now: now))
        }
    }
}
