import NoteCore
import NoteCoreTesting
import NoteStore
import NoteStoreTesting
import Testing

@testable import NoteUI

@MainActor
struct SearchModelTests {
    @Test func aQueryShowsTheNotesItMatches() async throws {
        let storage = try NoteDatabase.openInMemory()
        let milk = Note.sample("buy milk")
        try await storage.save(contentsOf: [milk, Note.sample("bread")])
        let model = SearchModel(changes: NoteChanges(storage: storage))

        try await model.typeAndRead("mil")

        #expect(model.shown.shownIDs == [milk.id])
    }

    @Test(arguments: ["", "  ", "*"])
    func aFieldWithNoWordInItShowsTheList(typed: String) async throws {
        let storage = try NoteDatabase.openInMemory()
        try await storage.save(Note.sample("buy milk"))
        let model = SearchModel(changes: NoteChanges(storage: storage))
        try await model.typeAndRead("milk")

        try await model.typeAndRead(typed)

        #expect(model.shown == .off)
    }

    @Test func aQuerySupersededBeforeItsTurnReadsNothingAndOnlyTheLatestShows() async throws {
        let storage = try NoteDatabase.openInMemory()
        let milk = Note.sample("milk")
        try await storage.save(contentsOf: [milk, Note.sample("mint")])
        let held = HeldStorage(storage)
        let model = SearchModel(changes: NoteChanges(storage: held))

        await held.hold(.searches)
        let first = Task { try await model.typeAndRead("m") }
        await held.waitForAHeldCall()
        let second = Task { try await model.typeAndRead("mi") }
        let third = Task { try await model.typeAndRead("milk") }
        await held.release()
        try await first.value
        try await second.value
        try await third.value

        #expect(await held.searched == ["m", "milk"])
        #expect(model.shown.shownIDs == [milk.id])
    }

    @Test func aQueryLeftForTheEmptyFieldWhileItReadsShowsNothing() async throws {
        let storage = try NoteDatabase.openInMemory()
        try await storage.save(Note.sample("milk"))
        let held = HeldStorage(storage)
        let model = SearchModel(changes: NoteChanges(storage: held))

        await held.hold(.searches)
        let reading = Task { try await model.typeAndRead("milk") }
        await held.waitForAHeldCall()
        try await model.typeAndRead("")
        await held.release()
        try await reading.value

        #expect(model.shown == .off)
    }

    @Test func emptyingTheFieldShowsTheList() async throws {
        let storage = try NoteDatabase.openInMemory()
        try await storage.save(Note.sample("milk"))
        let model = SearchModel(changes: NoteChanges(storage: storage))
        try await model.typeAndRead("milk")

        model.emptyField()

        #expect(model.typed.isEmpty)
        #expect(model.shown == .off)
    }

    @Test func theLastResultsStayWhileTheNextQueryReads() async throws {
        let storage = try NoteDatabase.openInMemory()
        let milk = Note.sample("milk")
        try await storage.save(milk)
        let held = HeldStorage(storage)
        let model = SearchModel(changes: NoteChanges(storage: held))
        #expect(model.shown == .off)
        try await model.typeAndRead("milk")

        await held.hold(.searches)
        let next = Task { try await model.typeAndRead("milky") }
        await held.waitForAHeldCall()

        #expect(model.shown.shownIDs == [milk.id])
        await held.release()
        try await next.value
        #expect(model.shown.shownIDs == [])
    }

    @Test func theFirstQueryShowsNothingUntilItIsRead() async throws {
        let storage = try NoteDatabase.openInMemory()
        let held = HeldStorage(storage)
        let model = SearchModel(changes: NoteChanges(storage: held))

        await held.hold(.searches)
        let reading = Task { try await model.typeAndRead("milk") }
        await held.waitForAHeldCall()

        #expect(model.shown == .on(.reading))
        await held.release()
        try await reading.value
    }
}

extension SearchModel {
    /// Types `typed` into the field, as the bar's binding does, and reads its results, as the screen does on the change.
    fileprivate func typeAndRead(_ typed: String) async throws {
        self.typed = typed
        try await readResults()
    }
}

extension Search {
    /// The notes the results show, or nil while they are off or still being read.
    fileprivate var shownIDs: [NoteID]? {
        if case .on(.read(let results)) = self { results.asTyped.map(\.id) } else { nil }
    }
}
