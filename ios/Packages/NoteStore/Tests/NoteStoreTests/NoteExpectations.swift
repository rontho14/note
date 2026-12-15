import NoteCore
import Testing

func expectTextDatesAndSavedStateUnchanged(_ stored: Note, _ note: Note) {
    #expect(Array(stored.text.utf8) == Array(note.text.utf8))
    #expect(stored.cursor == note.cursor)
    #expect(stored.createdAt == note.createdAt)
    #expect(stored.modifiedAt == note.modifiedAt)
    #expect(stored.saveState == note.saveState)
}
