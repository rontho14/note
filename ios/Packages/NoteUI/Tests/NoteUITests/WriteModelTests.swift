import Foundation
import NoteCore
import NoteCoreTesting
import NoteStore
import NoteStoreTesting
import SwiftUI
import Testing

@testable import NoteUI

@MainActor
struct WriteModelTests {
    let storage: SQLiteNoteStorage
    let model: WriteModel

    init() throws {
        storage = try NoteDatabase.openInMemory()
        model = WriteModel(changes: ChangeQueue(storage: storage))
    }

    @Test func typedTextIsSavedByteForByteWithItsCursor() async throws {
        let text = "Emoji 👩🏽‍💻 and combining e\u{301}\r\nCRLF"
        type(text, caretAfter: "Emoji 👩🏽‍💻")

        try await model.storeText(now: .minutes(10))

        let saved = try #require(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)))
        #expect(Array(saved.text.utf8) == Array(text.utf8))
        #expect(saved.cursor == "Emoji 👩🏽‍💻".utf8.count)
        #expect(saved.createdAt == .minutes(10))
    }

    @Test func erasingASavedDraftDeletesItAndTypingAgainStartsANewNote() async throws {
        type("first")
        try await model.storeText(now: .minutes(10))
        let first = try #require(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)))

        type("  ")
        try await model.storeText(now: .minutes(11))
        #expect(try await storage.note(id: first.id) == nil)

        type("second")
        try await model.storeText(now: .minutes(12))
        let second = try #require(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)))
        #expect(second.id != first.id)
        #expect(second.createdAt == .minutes(12))
    }

    @Test func emptyingASavedNoteTrashesItWithTheLastTextOnScreenAndTypingAgainStartsANewNote() async throws {
        let saved = Note.sample("abc", modifiedAt: .minutes(1), saveState: .saved(at: .minutes(1)))
        try await storage.save(saved)
        _ = try await model.open(id: saved.id)

        type("abcdef")
        type("")
        try await model.storeText(now: .minutes(10))
        type("next")
        try await model.storeText(now: .minutes(11))

        let trashed = try #require(try await storage.note(id: saved.id))
        #expect(trashed.text == "abcdef")
        #expect(trashed.trashState == .trashed(at: .minutes(10)))
        #expect(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0))?.text == "next")
    }

    @Test func overlappingStoresStoreOneNote() async throws {
        type("once")

        async let debounced: Void = model.storeText(now: .minutes(10))
        async let backgrounded: Void = model.storeText(now: .minutes(10))
        _ = try await (debounced, backgrounded)
        type("")
        try await model.storeText(now: .minutes(11))

        #expect(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)) == nil)
    }

    @Test func aDraftFromInsideTheWindowReopensWithItsCaret() async throws {
        try await storage.save(Note.sample("older", modifiedAt: .minutes(7)))
        try await storage.save(Note.sample("newest e\u{301}", cursor: 6, modifiedAt: .minutes(8)))

        try await model.loadRecentUnsavedNote(now: .minutes(10))

        #expect(model.text == "newest e\u{301}")
        #expect(caret() == 6)
    }

    @Test func aReopenedDraftKeepsItsIDWhenEdited() async throws {
        let draft = Note.sample("kept", cursor: 4, modifiedAt: .minutes(8))
        try await storage.save(draft)
        try await model.loadRecentUnsavedNote(now: .minutes(10))

        type("kept going")
        try await model.storeText(now: .minutes(11))

        let saved = try #require(try await storage.note(id: draft.id))
        #expect(saved.text == "kept going")
        #expect(saved.createdAt == draft.createdAt)
    }

    @Test func returningOutsideTheWindowStartsABlankNoteAndKeepsTheDraftStored() async throws {
        type("put away")
        try await model.storeOnLeavingTheApp(now: .minutes(10))
        let putAway = try #require(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)))

        try await model.returnToForeground(now: .minutes(16))
        #expect(model.text.isEmpty)
        type("fresh")
        try await model.storeText(now: .minutes(16))

        #expect(try await storage.note(id: putAway.id)?.text == "put away")
        let fresh = try #require(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(10)))
        #expect(fresh.id != putAway.id)
    }

    @Test func aReturnWaitsForTheSaveInFlightSoTheDraftStaysStored() async throws {
        let held = HeldStorage(storage)
        let model = WriteModel(changes: ChangeQueue(storage: held))
        model.text = "kept"
        try await model.storeText(now: .minutes(10))
        let draft = try #require(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)))

        model.text = "kept more"
        await held.hold(.saves)
        let backgroundSave = Task { try await model.storeOnLeavingTheApp(now: .minutes(10)) }
        await held.waitForAHeldCall()
        let foregroundReturn = Task { try await model.returnToForeground(now: .minutes(16)) }
        await held.release()
        try await backgroundSave.value
        try await foregroundReturn.value
        try await model.storeText(now: .minutes(16))

        #expect(model.text.isEmpty)
        #expect(try await storage.note(id: draft.id)?.text == "kept more")
    }

    @Test func openingANoteShowsItWithItsCaret() async throws {
        let listed = Note.sample("listed e\u{301}", cursor: 6, modifiedAt: .minutes(1))
        try await storage.save(listed)

        #expect(try await model.open(id: listed.id) == .draft)

        #expect(model.text == "listed e\u{301}")
        #expect(caret() == 6)
    }

    @Test func aSearchResultOpensASavedNoteWithTheCaretAtItsMatch() async throws {
        let saved = Note.sample(
            "Café com a Ana", cursor: 0, modifiedAt: .minutes(1), saveState: .saved(at: .minutes(1)))
        try await storage.save(saved)

        #expect(try await model.open(id: saved.id, caretAt: "Café com a ".utf8.count) == .savedNote)

        #expect(caret() == "Café com a ".utf8.count)
    }

    @Test func aCaretOffsetInsideACharacterMovesBackToItsStart() async throws {
        let note = Note.sample("e\u{301}x", modifiedAt: .minutes(1))
        try await storage.save(note)

        _ = try await model.open(id: note.id, caretAt: 1)

        #expect(caret() == 0)
    }

    @Test func anOpenedNoteIsTheOneEdited() async throws {
        let listed = Note.sample("listed", modifiedAt: .minutes(1))
        try await storage.save(listed)

        _ = try await model.open(id: listed.id)
        type("listed, edited")
        try await model.storeText(now: .minutes(11))

        #expect(try await storage.note(id: listed.id)?.text == "listed, edited")
        #expect(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0))?.id == listed.id)
    }

    @Test func openingANoteThatIsGoneLeavesTheScreenAsItWas() async throws {
        type("on screen")

        _ = try await model.open(id: NoteID(rawValue: UUID()))

        #expect(model.text == "on screen")
    }

    @Test func onlyTextThatWasNeverSavedHoldsWrite() async throws {
        #expect(model.leaving == .free)
        type("typed")
        #expect(model.leaving == .held)
        try await model.storeText(now: .minutes(1))
        #expect(model.leaving == .held)
        type(" ")
        #expect(model.leaving == .free)

        let saved = Note.sample("saved", saveState: .saved(at: .minutes(1)))
        try await storage.save(saved)
        _ = try await model.open(id: saved.id)
        #expect(model.leaving == .free)
    }

    @Test func askingToSaveStoresTheTextTypedSinceThePauseBeforeRaisingTheSheet() async throws {
        type("typed just now")

        try await model.askToSave(now: .minutes(10))

        #expect(model.saveSheet == .up(title: ""))
        #expect(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0))?.text == "typed just now")
    }

    @Test func theSheetOffersARenamedDraftsTitleAsStoredAndNothingForAnUntitledOne() async throws {
        type("untitled")
        try await model.askToSave(now: .minutes(10))
        #expect(model.saveSheet == .up(title: ""))
        model.dismissSaveSheet()

        let renamed = Note.sample("renamed", modifiedAt: .minutes(1), title: "Two\nlines e\u{301}")
        try await storage.save(renamed)
        _ = try await model.open(id: renamed.id)
        try await model.askToSave(now: .minutes(11))
        guard case .up(let title) = model.saveSheet else {
            Issue.record("the save sheet rose")
            return
        }
        #expect(Array(title.utf8) == Array("Two\nlines e\u{301}".utf8))
    }

    @Test func theSheetsSaveIsCarriedOutOnLeavingAndOnlyTheFirstAnswerCounts() async throws {
        type("to save")
        try await model.askToSave(now: .minutes(10))
        let draft = try #require(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)))

        model.answerSaveSheet(.save(title: "A title"))
        model.answerSaveSheet(.delete)
        #expect(model.saveSheet == .down)
        let left = try await model.leave(now: .minutes(11))

        let saved = try #require(try await storage.note(id: draft.id))
        #expect(saved.title == "A title")
        #expect(saved.saveState == .saved(at: .minutes(11)))
        #expect(saved.trashState == .outside)
        #expect(saved.modifiedAt == draft.modifiedAt)
        #expect(model.text.isEmpty)
        #expect(left == .savedNote(draft.id))
    }

    @Test func theSheetsDeleteTrashesTheNoteOnLeavingAndBlanksWrite() async throws {
        type("to delete")
        try await model.askToSave(now: .minutes(10))
        let draft = try #require(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)))

        model.answerSaveSheet(.delete)
        let left = try await model.leave(now: .minutes(11))

        #expect(try await storage.note(id: draft.id)?.trashState == .trashed(at: .minutes(11)))
        #expect(model.text.isEmpty)
        #expect(left == .nothingToShow)
    }

    @Test func dismissingTheSheetLeavesTheNoteADraftOnWrite() async throws {
        type("kept")
        try await model.askToSave(now: .minutes(10))

        model.dismissSaveSheet()
        model.answerSaveSheet(.delete)
        _ = try await model.leave(now: .minutes(11))

        #expect(model.text == "kept")
        #expect(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0))?.isDraft == true)
    }

    @Test func leavingAnEditedSavedNoteSavesItStraightAndBlanksWrite() async throws {
        let saved = Note.sample("saved", modifiedAt: .minutes(1), saveState: .saved(at: .minutes(1)))
        try await storage.save(saved)
        _ = try await model.open(id: saved.id)

        type("saved, edited")
        let left = try await model.leave(now: .minutes(10))

        let stored = try #require(try await storage.note(id: saved.id))
        #expect(stored.text == "saved, edited")
        #expect(stored.saveState == .saved(at: .minutes(10)))
        #expect(!stored.hasUnsavedEdits)
        #expect(model.text.isEmpty)
        #expect(left == .savedNote(saved.id))
    }

    @Test func leavingAnUnchangedSavedNoteStoresNothingAndBlanksWrite() async throws {
        let saved = Note.sample("saved", modifiedAt: .minutes(1), saveState: .saved(at: .minutes(2)))
        try await storage.save(saved)
        _ = try await model.open(id: saved.id)

        let left = try await model.leave(now: .minutes(10))

        #expect(try await storage.note(id: saved.id)?.saveState == .saved(at: .minutes(2)))
        #expect(model.text.isEmpty)
        #expect(left == .savedNote(saved.id))
    }

    @Test func leavingWhileWriteHoldsUnsavedTextDoesNothing() async throws {
        type("held")

        _ = try await model.leave(now: .minutes(10))

        #expect(model.text == "held")
        #expect(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)) == nil)
    }

    @Test func leavingErasedTextStoresTheErasure() async throws {
        type("erased")
        try await model.storeText(now: .minutes(1))
        type("")

        _ = try await model.leave(now: .minutes(10))

        #expect(try await storage.mostRecentUnsavedNote(modifiedAfter: .minutes(0)) == nil)
    }

    @Test func returningOutsideTheWindowWhileTheSheetIsUpLeavesWriteAsItIs() async throws {
        type("asked")
        try await model.askToSave(now: .minutes(10))
        try await model.storeOnLeavingTheApp(now: .minutes(10))

        try await model.returnToForeground(now: .minutes(16))

        #expect(model.text == "asked")
        #expect(model.saveSheet == .up(title: ""))
    }

    @Test func buildingThePageShapesTheTextOnWriteWithItsTitleAndStoresNothing() async throws {
        let saved = Note.sample("Plan", modifiedAt: .minutes(1), title: "Trip", saveState: .saved(at: .minutes(1)))
        try await storage.save(saved)
        _ = try await model.open(id: saved.id)
        type("Plan\nA paragraph typed on write and never stored, long enough to be one.")

        await model.buildPage()

        guard case .built(let page, _) = model.page else {
            Issue.record("the page was never built")
            return
        }
        #expect(page.title == "Trip")
        #expect(page.rows.count == 2)
        #expect(page.text == model.text)
        #expect(try await storage.note(id: saved.id)?.text == "Plan")
    }

    @Test func buildingThePageOnAWriteOfOnlyWhitespaceGivesABlankPage() async {
        type(" \n\t")

        await model.buildPage()

        guard case .blank = model.page else {
            Issue.record("the page is \(model.page), not blank")
            return
        }
    }

    @Test func typingAfterThePageIsBuiltDrawsTheNewTextPlainUntilItIsBuiltAgain() async {
        type("Groceries:\nmilk")
        await model.buildPage()

        type("Groceries:\nmilk\neggs")

        guard case .plain(let text) = model.page else {
            Issue.record("the page is \(model.page), not the new text plain")
            return
        }
        #expect(text == "Groceries:\nmilk\neggs")
        await model.buildPage()
        guard case .built(let page, _) = model.page else {
            Issue.record("the page was never built again")
            return
        }
        #expect(page.text == model.text)
    }

    @Test func aPageBuiltForANoteIsBuiltAgainWhenTheNoteIsOpenedRenamed() async throws {
        let saved = Note.sample("Same text", modifiedAt: .minutes(1), title: "Old", saveState: .saved(at: .minutes(1)))
        try await storage.save(saved)
        _ = try await model.open(id: saved.id)
        await model.buildPage()

        try await storage.rename(id: saved.id, title: "New")
        _ = try await model.open(id: saved.id)
        await model.buildPage()

        guard case .built(let page, _) = model.page else {
            Issue.record("the page was never built")
            return
        }
        #expect(page.title == "New")
    }

    @Test func aSavedNoteOpensToBeReadFromItsTop() async throws {
        let saved = Note.sample("read me", cursor: 4, modifiedAt: .minutes(1), saveState: .saved(at: .minutes(1)))
        try await storage.save(saved)

        #expect(try await model.open(id: saved.id) == .savedNote)
        #expect(caret() == 0)
    }

    @Test func aQuickTripOutKeepsANoteLastEditedLongAgo() async throws {
        let old = Note.sample("call the plumber", modifiedAt: .minutes(1), saveState: .saved(at: .minutes(1)))
        try await storage.save(old)
        _ = try await model.open(id: old.id)

        try await model.storeOnLeavingTheApp(now: .minutes(10_000))

        try await model.returnToForeground(now: .minutes(10_001))
        #expect(model.text == "call the plumber")
    }

    @Test func aReturnWithoutLeavingKeepsTheNote() async throws {
        type("never left")
        try await model.storeText(now: .minutes(1))

        try await model.returnToForeground(now: .minutes(100))
        #expect(model.text == "never left")
    }

    @Test func comingBackFromViewMovesAnOffScreenCaretToTheFirstLineViewShowed() async {
        type("First line of the note.\nSecond line of the note.\nThird line of the note.")
        await model.buildPage()

        model.returnFromView(showing: 1..<2)
        #expect(caret() == "First line of the note.\n".utf8.count)

        model.returnFromView(showing: 1..<3)
        #expect(caret() == "First line of the note.\n".utf8.count, "a caret on a line view showed stays")
    }

    private func type(_ text: String, caretAfter prefix: String? = nil) {
        model.text = text
        let caret = prefix.map { text.utf8.index(text.startIndex, offsetBy: $0.utf8.count) } ?? text.endIndex
        model.selection = TextSelection(insertionPoint: caret)
    }

    private func caret() -> Int? {
        guard case .selection(let range)? = model.selection?.indices else {
            return nil
        }
        return model.text.utf8.distance(from: model.text.startIndex, to: range.upperBound)
    }
}
