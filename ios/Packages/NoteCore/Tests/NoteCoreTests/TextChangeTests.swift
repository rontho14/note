import Foundation
import NoteCoreTesting
import Testing

@testable import NoteCore

struct TextChangeTests {
    let newID = NoteID(rawValue: UUID())

    @Test func newTextIsStoredByteForByteUnderTheNewIDWithItsCaret() throws {
        let text = "Emoji 👩🏽‍💻 and combining e\u{301}\r\nCRLF"
        let caret = text.utf8.index(text.startIndex, offsetBy: "Emoji 👩🏽‍💻".utf8.count)

        let stored = try #require(started(change(.typed(text, caret: caret), over: .notYet, now: .minutes(10))))

        #expect(Array(stored.text.utf8) == Array(text.utf8))
        #expect(stored.cursor == "Emoji 👩🏽‍💻".utf8.count)
        #expect(stored.id == newID)
        #expect(stored.createdAt == .minutes(10))
        #expect(stored.modifiedAt == .minutes(10))
    }

    @Test func erasedTextOverNoStoredNoteChangesNothing() {
        #expect(changesNothing(change(.erased, over: .notYet, now: .minutes(10))))
    }

    @Test func erasingADraftDeletesIt() {
        let draft = Note.sample("first", modifiedAt: .minutes(10))

        #expect(deleted(change(.erased, over: .stored(draft, opened: draft), now: .minutes(11))) == draft.id)
    }

    @Test func erasingASavedNoteTrashesItAsItWasOpened() throws {
        let opened = Note.sample(
            "kept 👩🏽‍💻 e\u{301}", cursor: 3, modifiedAt: .minutes(5), title: "Title", saveState: .saved(at: .minutes(6)))
        let stored = opened.edited(to: .typed("k", caret: "k".endIndex), now: .minutes(10))

        let trashed = try #require(
            trashed(change(.erased, over: .stored(stored, opened: opened), now: .minutes(11))))

        #expect(trashed.id == opened.id)
        #expect(Array(trashed.text.utf8) == Array(opened.text.utf8))
        #expect(trashed.cursor == 3)
        #expect(trashed.title == "Title")
        #expect(trashed.modifiedAt == .minutes(5))
        #expect(trashed.saveState == .saved(at: .minutes(6)))
        #expect(trashed.trashState == .trashed(at: .minutes(11)))
    }

    @Test func editingTheTextMovesModifiedAtAndKeepsTheNote() throws {
        let draft = Note.sample("one", createdAt: .minutes(10), modifiedAt: .minutes(10))

        let stored = try #require(
            stored(
                change(
                    .typed("one two", caret: "one two".endIndex), over: .stored(draft, opened: draft), now: .minutes(11)
                )))

        #expect(stored.id == draft.id)
        #expect(stored.text == "one two")
        #expect(stored.createdAt == .minutes(10))
        #expect(stored.modifiedAt == .minutes(11))
    }

    @Test func movingOnlyTheCaretStoresItAndKeepsModifiedAt() throws {
        let draft = Note.sample("caret", cursor: 5, modifiedAt: .minutes(10))

        let stored = try #require(
            stored(
                change(
                    .typed("caret", caret: "caret".startIndex), over: .stored(draft, opened: draft), now: .minutes(11)))
        )

        #expect(stored.cursor == 0)
        #expect(stored.modifiedAt == .minutes(10))
    }

    @Test func nothingChangedChangesNothing() {
        let draft = Note.sample("same", cursor: 4, modifiedAt: .minutes(10))

        #expect(
            changesNothing(
                change(.typed("same", caret: "same".endIndex), over: .stored(draft, opened: draft), now: .minutes(11))))
    }

    @Test func aChangeOfNormalizationIsAnEdit() throws {
        let draft = Note.sample("\u{E9}", cursor: 2, modifiedAt: .minutes(10))
        let decomposed = "e\u{301}"

        let stored = try #require(
            stored(
                change(
                    .typed(decomposed, caret: decomposed.endIndex), over: .stored(draft, opened: draft),
                    now: .minutes(11))))

        #expect(Array(stored.text.utf8) == Array(decomposed.utf8))
        #expect(stored.modifiedAt == .minutes(11))
    }

    private func change(_ screen: TextOnScreen, over note: StoredNote, now: Date) -> TextChange {
        TextChange(storing: screen, over: note, now: now, newID: newID)
    }

    private func changesNothing(_ change: TextChange) -> Bool {
        if case .nothing = change {
            return true
        }
        return false
    }

    private func deleted(_ change: TextChange) -> NoteID? {
        guard case .delete(let id) = change else {
            return nil
        }
        return id
    }

    private func trashed(_ change: TextChange) -> Note? {
        guard case .trash(let note) = change else {
            return nil
        }
        return note
    }

    private func started(_ change: TextChange) -> Note? {
        guard case .start(let note) = change else {
            return nil
        }
        return note
    }

    private func stored(_ change: TextChange) -> Note? {
        guard case .store(let note) = change else {
            return nil
        }
        return note
    }
}
