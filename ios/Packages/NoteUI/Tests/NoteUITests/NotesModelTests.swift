import Foundation
import NoteCore
import NoteCoreTesting
import NoteStore
import NoteStoreTesting
import Testing

@testable import NoteUI

@MainActor
struct NotesModelTests {
    @Test func theModelShowsNothingUntilTheStoreAnswersThenFollowsEveryChange() async throws {
        let storage = try NoteDatabase.openInMemory()
        let model = NotesModel(changes: ChangeQueue(storage: storage))
        #expect(model.summaries == .reading)
        let following = Task { try await model.follow() }
        defer { following.cancel() }

        try await waitUntil { model.summaries.map { $0.map(\.preview) } == .read([]) }
        let note = Note.sample("written", modifiedAt: .minutes(1))
        try await storage.save(note)
        try await waitUntil { model.summaries.map { $0.map(\.preview) } == .read(["written"]) }
        try await storage.deletePermanently(id: note.id)
        try await waitUntil { model.summaries.map { $0.map(\.preview) } == .read([]) }
    }

    @Test func aNoteDeletedWhileLeavingWriteStoresItGoesToTheTrashAfterThatStore() async throws {
        let storage = try NoteDatabase.openInMemory()
        let saved = Note.sample("saved", modifiedAt: .minutes(1), saveState: .saved(at: .minutes(1)))
        try await storage.save(saved)
        let held = HeldStorage(storage)
        let changes = ChangeQueue(storage: held)
        let write = WriteModel(changes: changes)
        let notes = NotesModel(changes: changes)
        _ = try await write.open(id: saved.id)
        write.text = "saved, edited"

        await held.hold(.saves)
        let leaving = Task { await write.leave(now: .minutes(10)) }
        await held.waitForAHeldCall()
        let deleting = Task { try await notes.moveToTrash(saved.id, now: .minutes(11)) }
        await held.release()
        _ = await leaving.value
        try await deleting.value

        let stored = try #require(try await storage.note(id: saved.id))
        #expect(stored.text == "saved, edited")
        #expect(stored.trashState == .trashed(at: .minutes(11)))
        #expect(notes.undoable == .shown(saved.id))
    }

    @Test func aNoteRenamedWhileLeavingWriteStoresItKeepsTheNewTitleAndTheTextFromWrite() async throws {
        let storage = try NoteDatabase.openInMemory()
        let saved = Note.sample("saved", modifiedAt: .minutes(1), title: "Old", saveState: .saved(at: .minutes(1)))
        try await storage.save(saved)
        let held = HeldStorage(storage)
        let changes = ChangeQueue(storage: held)
        let write = WriteModel(changes: changes)
        let notes = NotesModel(changes: changes)
        _ = try await write.open(id: saved.id)
        write.text = "saved, edited"

        try await notes.startRenaming(saved.id)

        await held.hold(.saves)
        let leaving = Task { await write.leave(now: .minutes(10)) }
        await held.waitForAHeldCall()
        let renaming = Task { try await notes.finishRenaming(typed: "New") }
        await held.release()
        _ = await leaving.value
        try await renaming.value

        let stored = try #require(try await storage.note(id: saved.id))
        #expect(stored.title == "New")
        #expect(stored.text == "saved, edited")
        #expect(notes.renameSheet == .hidden)
    }

    @Test func onlyTheRenameSheetsFirstAnswerCounts() async throws {
        let storage = try NoteDatabase.openInMemory()
        let model = NotesModel(changes: ChangeQueue(storage: storage))
        let note = Note.sample("text", title: "Old", saveState: .saved(at: .minutes(1)))
        try await storage.save(note)

        try await model.startRenaming(note.id)
        try await model.finishRenaming(typed: "New")
        try await model.finishRenaming(typed: "Second tap")

        #expect(try await storage.note(id: note.id)?.title == "New")
    }

    @Test func theRenameSheetStartsFromTheTitleAsStoredNotAsTheListDrawsIt() async throws {
        let storage = try NoteDatabase.openInMemory()
        let model = NotesModel(changes: ChangeQueue(storage: storage))
        let note = Note.sample("text", title: "Two\nlines e\u{301}", saveState: .saved(at: .minutes(1)))
        try await storage.save(note)

        try await model.startRenaming(note.id)

        guard case .shown(let title) = model.renameSheet else {
            Issue.record("the rename sheet rose")
            return
        }
        #expect(Array(title.utf8) == Array("Two\nlines e\u{301}".utf8))
    }

    @Test func theMoveSheetKnowsTheNotesDrawerAndOnlyItsFirstAnswerMovesTheNote() async throws {
        let storage = try NoteDatabase.openInMemory()
        let model = NotesModel(changes: ChangeQueue(storage: storage))
        let work = DrawerID(rawValue: UUID())
        try await storage.nameDrawer(id: work, name: "Work")
        let note = Note.sample("text", saveState: .saved(at: .minutes(1)))
        try await storage.save(note)

        try await model.startMoving(note.id)
        #expect(model.moveSheet == .shown(NoteToMove(id: note.id, drawer: .unsorted)))
        try await model.finishMoving(to: .drawer(work))
        try await model.finishMoving(to: .unsorted)

        #expect(model.moveSheet == .hidden)
        #expect(try await storage.drawer(of: note.id) == .drawer(work))
    }

    @Test func undoTakesTheNoteOutOfTheTrashAndLowersThePill() async throws {
        let storage = try NoteDatabase.openInMemory()
        let model = NotesModel(changes: ChangeQueue(storage: storage))
        let note = Note.sample("deleted", modifiedAt: .minutes(1), saveState: .saved(at: .minutes(1)))
        try await storage.save(note)
        try await model.moveToTrash(note.id, now: .minutes(2))

        try await model.undo(note.id)

        #expect(model.undoable == .hidden)
        let restored = try #require(try await storage.note(id: note.id))
        #expect(restored.trashState == .outside)
        #expect(restored.modifiedAt == .minutes(1))
    }

    @Test func aRenameThatFailsBringsTheSheetBackWithTheTypedTitle() async throws {
        let storage = try NoteDatabase.openInMemory()
        let failing = HeldStorage(storage)
        let model = NotesModel(changes: ChangeQueue(storage: failing))
        let note = Note.sample("text", title: "Old", saveState: .saved(at: .minutes(1)))
        try await storage.save(note)
        try await model.startRenaming(note.id)
        await failing.fail(.listChanges, with: .phoneIsFull)

        await #expect(throws: NoteStorageError.phoneIsFull) { try await model.finishRenaming(typed: "New") }

        #expect(model.renameSheet == .shown("New"))
        #expect(try await storage.note(id: note.id)?.title == "Old")
    }
}
