import Foundation
import NoteCore
import NoteCoreTesting
import Testing

struct SavingTests {
    @Test func savingKeepsTextCaretModifiedAtAndTitleAndMarksTheNoteSaved() {
        let text = "Emoji 👩🏽‍💻 and combining e\u{301}\r\n"
        let note = Note.sample(text, cursor: 4, modifiedAt: .minutes(3), title: "Kept")

        let saved = note.saved(now: .minutes(9))

        #expect(Array(saved.text.utf8) == Array(text.utf8))
        #expect(saved.cursor == 4)
        #expect(saved.modifiedAt == .minutes(3))
        #expect(saved.title == "Kept")
        #expect(saved.saveState == .saved(at: .minutes(9)))
        #expect(!saved.isDraft)
    }

    @Test(arguments: [
        ("A title", "A title"),
        ("  spaced\n", "  spaced\n"),
        ("e\u{301}", "e\u{301}"),
        ("", nil),
        (" \t\n", nil),
    ])
    func aTitleIsKeptAsTypedUnlessItIsOnlyWhitespace(typed: String, title: String?) {
        #expect(Note.title(typed: typed).map { Array($0.utf8) } == title.map { Array($0.utf8) })
    }

    @Test func savingWithATitleKeepsTheTitleAsTypedAndMarksTheNoteSaved() {
        let saved = Note.sample("text", title: "Earlier").saved(title: "  New\n", now: .minutes(1))

        #expect(saved.title == "  New\n")
        #expect(saved.saveState == .saved(at: .minutes(1)))
    }

    @Test(arguments: [
        (SaveState.draft, true),
        (.saved(at: .minutes(5)), false),
        (.saved(at: .minutes(6)), false),
        (.saved(at: .minutes(4)), true),
    ])
    func aNoteHasUnsavedEditsWhenItIsADraftOrWasEditedAfterItsSave(saveState: SaveState, hasUnsavedEdits: Bool) {
        #expect(Note.sample("text", modifiedAt: .minutes(5), saveState: saveState).hasUnsavedEdits == hasUnsavedEdits)
    }

    @Test func leavingErasedTextStoresItAsTextChangeDecides() {
        let saved = Note.sample("stored", saveState: .saved(at: .minutes(1)))

        #expect(
            trashed(
                LeavingWrite(.erased, over: .stored(saved, opened: saved), answer: .unanswered, now: .minutes(9)))
                != nil
        )
        #expect(isNothing(LeavingWrite(.erased, over: .notYet, answer: .unanswered, now: .minutes(9))))
    }

    @Test(arguments: [StoredNote.notYet, StoredNote.notYet.storing(Note.sample("draft"))])
    func leavingTextThatWasNeverSavedAsksFirst(stored: StoredNote) {
        guard
            case .askFirst = LeavingWrite(
                .typed("typed", caret: "typed".endIndex), over: stored, answer: .unanswered, now: .minutes(9))
        else {
            Issue.record("expected askFirst")
            return
        }
    }

    @Test func leavingASavedNoteEditedSinceItsSaveSavesItWithTheTextOnScreen() throws {
        let saved = Note.sample("saved", modifiedAt: .minutes(1), saveState: .saved(at: .minutes(1)))

        let note = try #require(
            self.saved(
                LeavingWrite(
                    .typed("saved, edited", caret: "saved, edited".endIndex), over: .stored(saved, opened: saved),
                    answer: .unanswered,
                    now: .minutes(9))))

        #expect(note.id == saved.id)
        #expect(note.text == "saved, edited")
        #expect(note.modifiedAt == .minutes(9))
        #expect(note.saveState == .saved(at: .minutes(9)))
    }

    @Test func leavingASavedNoteEditedAfterTheClockWentBackSavesTheTextOnScreen() throws {
        let saved = Note.sample("saved", modifiedAt: .minutes(5), saveState: .saved(at: .minutes(5)))

        let note = try #require(
            self.saved(
                LeavingWrite(
                    .typed("saved, edited", caret: "saved, edited".endIndex), over: .stored(saved, opened: saved),
                    answer: .unanswered,
                    now: .minutes(3))))

        #expect(note.text == "saved, edited")
        #expect(note.saveState == .saved(at: .minutes(3)))
    }

    @Test func leavingASavedNoteWithNothingNewStoresNothing() {
        let saved = Note.sample("saved", modifiedAt: .minutes(1), saveState: .saved(at: .minutes(2)))

        #expect(
            isNothing(
                LeavingWrite(
                    .typed("saved", caret: "saved".endIndex), over: .stored(saved, opened: saved), answer: .unanswered,
                    now: .minutes(9))))
    }

    @Test func leavingAfterTheSheetsSaveSavesTheDraftWithItsTitleInItsDrawer() throws {
        let draft = Note.sample("draft", modifiedAt: .minutes(1))
        let work = NoteDrawer.drawer(DrawerID(rawValue: UUID()))

        guard
            case .apply(.file(let note, in: let drawer)) = LeavingWrite(
                .typed("draft", caret: "draft".endIndex), over: .stored(draft, opened: draft),
                answer: .answered(.save(SaveSheetFields(title: "Title", drawer: work))), now: .minutes(9))
        else {
            Issue.record("expected the draft to be filed")
            return
        }

        #expect(drawer == work)
        #expect(note.id == draft.id)
        #expect(note.title == "Title")
        #expect(note.saveState == .saved(at: .minutes(9)))
        #expect(note.modifiedAt == .minutes(1))
    }

    @Test func leavingAfterTheSheetsDeleteTrashesTheDraft() throws {
        let draft = Note.sample("draft")

        let note = try #require(
            trashed(
                LeavingWrite(
                    .typed("draft", caret: "draft".endIndex), over: .stored(draft, opened: draft),
                    answer: .answered(.delete),
                    now: .minutes(9))))

        #expect(note.id == draft.id)
        #expect(note.trashState == .trashed(at: .minutes(9)))
    }

    private func saved(_ leaving: LeavingWrite) -> Note? {
        guard case .apply(.save(let note)) = leaving else {
            return nil
        }
        return note
    }

    private func trashed(_ leaving: LeavingWrite) -> Note? {
        guard case .apply(.trash(let note)) = leaving else {
            return nil
        }
        return note
    }

    private func isNothing(_ leaving: LeavingWrite) -> Bool {
        if case .apply(.nothing) = leaving {
            return true
        }
        return false
    }
}
