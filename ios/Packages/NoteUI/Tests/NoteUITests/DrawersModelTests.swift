import Foundation
import NoteCore
import NoteCoreTesting
import NoteStore
import NoteStoreTesting
import Testing

@testable import NoteUI

@MainActor
struct DrawersModelTests {
    let storage: SQLiteNoteStorage
    let changes: ChangeQueue
    let model: DrawersModel

    init() throws {
        storage = try NoteDatabase.openInMemory()
        changes = ChangeQueue(storage: storage)
        model = DrawersModel(changes: changes)
    }

    @Test func theDrawersAreNothingUntilTheStoreAnswersThenFollowIt() async throws {
        #expect(model.drawers == .reading)
        let following = Task { try await model.followDrawers() }
        defer { following.cancel() }

        try await waitUntil { model.drawers == .read(DrawerList(unsortedCount: 0, drawers: [])) }
        try await storage.save(Note.sample("saved", saveState: .saved(at: .minutes(1))))
        try await waitUntil { model.drawers == .read(DrawerList(unsortedCount: 1, drawers: [])) }
    }

    @Test func aNewDrawerIsStoredUnderTheIDItsRowWasNamedWithAndOnlyOnce() async throws {
        let following = Task { try await model.followDrawers() }
        defer { following.cancel() }
        try await model.startAdding()
        let id = try model.idBeingNamed()
        model.typedName = "Work"

        #expect(try await model.finishNaming(id) == .drawer(id))
        #expect(try await model.finishNaming(id) == .nothing)

        try await waitUntil { model.naming == .nothing }
        #expect(try await storedDrawers() == [DrawerSummary(id: id, name: "Work", savedNoteCount: 0)])
    }

    @Test(arguments: ["", " \t"])
    func aBlankNameAddsNoDrawerAndLeavesARenamedOneAsItWas(blank: String) async throws {
        try await model.startAdding()
        model.typedName = blank
        try await model.finishNaming(try model.idBeingNamed())
        #expect(try await storedDrawers() == [])

        let work = try await addWork()
        try await model.startRenaming(work)
        #expect(model.typedName == "Work")
        model.typedName = blank
        try await model.finishNaming(work.id)

        #expect(model.naming == .nothing)
        #expect(try await storedDrawers() == [work])
    }

    @Test func startingOnAnotherNameKeepsTheOneTypedAndALateEndOfTheFirstLeavesTheSecondOpen() async throws {
        let work = try await addWork()
        try await model.startAdding()
        let added = try model.idBeingNamed()
        model.typedName = "Travel"

        try await model.startRenaming(work)
        try await model.finishNaming(added)

        #expect(model.naming == .typing(work.id))
        #expect(model.typedName == "Work")
        #expect(try await storedDrawers().map(\.name) == ["Work", "Travel"])
    }

    @Test func aTypedNameShowsInItsRowWhileItIsStoredAndNoOtherRowTakesOver() async throws {
        let held = HeldStorage(storage)
        let model = DrawersModel(changes: ChangeQueue(storage: held))
        let work = try await addWork()
        let following = Task { try await model.followDrawers() }
        defer { following.cancel() }
        try await waitUntil { model.drawers.map(\.drawers) == .read([work]) }
        try await model.startRenaming(work)
        model.typedName = "Office"
        await held.hold(.listChanges)

        let storing = Task { try await model.finishNaming(work.id) }
        await held.waitForAHeldCall()
        #expect(model.drawers.map { $0.drawers.map(\.name) } == .read(["Office"]))
        try await model.startAdding()
        #expect(model.naming == .storing(work.id, name: "Office"))

        await held.release()
        _ = try await storing.value
        try await waitUntil { model.naming == .nothing }
        #expect(model.drawers.map { $0.drawers.map(\.name) } == .read(["Office"]))
    }

    @Test func endingANameAgainWhileItIsStoredStillSaysWhichDrawerItNamed() async throws {
        let held = HeldStorage(storage)
        let model = DrawersModel(changes: ChangeQueue(storage: held))
        try await model.startAdding()
        let id = try model.idBeingNamed()
        model.typedName = "Work"
        await held.hold(.listChanges)
        let first = Task { try await model.finishNaming() }
        await held.waitForAHeldCall()

        #expect(try await model.finishNaming() == .drawer(id))

        await held.release()
        #expect(try await first.value == .drawer(id))
    }

    @Test func aNameThatCannotBeStoredStaysInItsField() async throws {
        let failing = HeldStorage(storage)
        let model = DrawersModel(changes: ChangeQueue(storage: failing))
        try await model.startAdding()
        let id = try model.idBeingNamed()
        model.typedName = "Work"
        await failing.fail(.listChanges, with: .phoneIsFull)

        await #expect(throws: NoteStorageError.phoneIsFull) { try await model.finishNaming(id) }

        #expect(model.naming == .typing(id))
        #expect(model.typedName == "Work")
        await failing.recover()
        try await model.finishNaming(id)
        #expect(try await storedDrawers().map(\.name) == ["Work"])
    }

    @Test func theTrashHidesANoteTheMomentItsThirtyDaysAreUp() async throws {
        let trashedAt = Date.minutes(0)
        try await storage.save(Note.sample("trashed", trashState: .trashed(at: trashedAt)))
        let following = Task { try await model.followTrash() }
        defer { following.cancel() }
        try await waitUntil { model.trash(listedAt: trashedAt) != .reading }

        #expect(model.trash(listedAt: trashedAt + thirtyDays).map { $0.map(\.summary.preview) } == .read(["trashed"]))
        #expect(model.trash(listedAt: trashedAt + thirtyDays + 60) == .read([]))
    }

    @Test(arguments: [
        (
            Note.sample("saved", saveState: .saved(at: .minutes(1)), trashState: .trashed(at: .minutes(2))),
            NoteSummary.Kind.saved(in: .unsorted)
        ),
        (Note.sample("draft", trashState: .trashed(at: .minutes(2))), NoteSummary.Kind.draft),
    ])
    func restoringTakesTheNoteOutOfTheTrashAndTheBubbleNamesWhereItWentOnceTheSheetIsDown(
        note: Note, kind: NoteSummary.Kind
    )
        async throws
    {
        try await storage.save(note)
        let following = Task { try await model.followTrash() }
        defer { following.cancel() }
        try await waitUntil { model.trash(listedAt: .minutes(2)).map(\.count) == .read(1) }
        let listed = try #require(model.trash(listedAt: .minutes(2)).readValue?.first)

        try await model.restore(listed)
        #expect(model.restoredBubble == .hidden, "no bubble while the sheet is up")
        model.showRestoredBubble()

        #expect(model.restoredBubble == .shown(kind))
        #expect(try await storage.note(id: note.id)?.trashState == .outside)
    }

    @Test func aSheetClosedWhileTheRestoreWaitsItsTurnStillNamesTheNote() async throws {
        let note = Note.sample("saved", saveState: .saved(at: .minutes(1)), trashState: .trashed(at: .minutes(2)))
        try await storage.save(note)
        let following = Task { try await model.followTrash() }
        defer { following.cancel() }
        try await waitUntil { model.trash(listedAt: .minutes(2)).map(\.count) == .read(1) }
        let listed = try #require(model.trash(listedAt: .minutes(2)).readValue?.first)
        let held = HeldStorage(storage)
        await held.hold(.saves)
        let earlierStore = Task { try await changes.run { _ in try await held.save(Note.sample("earlier")) } }
        await held.waitForAHeldCall()

        let restoring = Task { try await model.restore(listed) }
        await Task.yield()
        model.showRestoredBubble()
        await held.release()
        try await earlierStore.value
        try await restoring.value

        #expect(model.restoredBubble == .shown(.saved(in: .unsorted)))
    }

    @Test func closingTheSheetWithNothingRestoredShowsNoBubble() {
        model.showRestoredBubble()

        #expect(model.restoredBubble == .hidden)
    }

    @Test func purgingDeletesOnlyNotesPastTheirThirtyDays() async throws {
        let now = Date.minutes(0) + 40 * day
        let expired = Note.sample("expired", trashState: .trashed(at: now - 31 * day))
        let kept = Note.sample("kept", trashState: .trashed(at: now - 29 * day))
        try await storage.save(contentsOf: [expired, kept])

        try await model.purgeExpired(now: now)

        #expect(try await storage.note(id: expired.id) == nil)
        #expect(try await storage.note(id: kept.id) != nil)
    }
}

extension DrawersModelTests {
    private func addWork() async throws -> DrawerSummary {
        let work = DrawerSummary(id: DrawerID(rawValue: UUID()), name: "Work", savedNoteCount: 0)
        try await storage.nameDrawer(id: work.id, name: work.name)
        return work
    }

    private func storedDrawers() async throws -> [DrawerSummary] {
        var lists = storage.drawerLists().makeAsyncIterator()
        return try #require(try await lists.next(isolation: #isolation)).drawers
    }
}

extension DrawersModel {
    fileprivate func idBeingNamed() throws -> DrawerID {
        guard case .typing(let id) = naming else {
            throw NotTyping()
        }
        return id
    }
}

private struct NotTyping: Error {}

private let day: TimeInterval = 24 * 60 * 60
private let thirtyDays = 30 * day
