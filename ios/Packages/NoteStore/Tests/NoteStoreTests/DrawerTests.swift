import Foundation
import GRDB
import NoteCore
import NoteCoreTesting
import Testing

@testable import NoteStore

struct DrawerTests {
    let database: DatabaseQueue
    let storage: SQLiteNoteStorage
    let work = DrawerID(rawValue: UUID())
    let travel = DrawerID(rawValue: UUID())

    init() async throws {
        database = try DatabaseQueue()
        storage = try NoteDatabase.migrated(database, by: migrator, copies: .neverMade)
        try await storage.nameDrawer(id: work, name: "Work")
        try await storage.nameDrawer(id: travel, name: "Travel")
    }

    @Test func aNewDrawerGoesLastAndARenamedOneKeepsItsPlaceAndItsNameByteForByte() async throws {
        let name = " Viagens 👩🏽‍💻 e\u{301} "
        try await storage.nameDrawer(id: work, name: name)
        try await storage.deleteDrawer(id: travel)
        let books = DrawerID(rawValue: UUID())
        try await storage.nameDrawer(id: books, name: "Books")

        let drawers = try await currentList().drawers

        #expect(drawers.map(\.id) == [work, books])
        #expect(drawers.first.map { Array($0.name.utf8) } == Array(name.utf8))
    }

    @Test func drawersKeepTheOrderTheyArePutInAndANewOneStillGoesLast() async throws {
        let books = DrawerID(rawValue: UUID())
        try await storage.nameDrawer(id: books, name: "Books")

        try await storage.orderDrawers([books, work, travel])
        let ideas = DrawerID(rawValue: UUID())
        try await storage.nameDrawer(id: ideas, name: "Ideas")

        #expect(try await currentList().drawers.map(\.id) == [books, work, travel, ideas])
    }

    @Test func eachDrawerCountsItsNotesAndDraftsOutsideTheTrashAndUnsortedCountsTheRest() async throws {
        let filed = (1...3).map { Note.sample("filed \($0)", saveState: .saved(at: .minutes(1))) }
        let draft = Note.sample("draft")
        let trashed = trashedCopy()
        try await storage.save(contentsOf: filed + [draft, trashed])
        try await file(filed + [draft, trashed], in: work)
        try await storage.save(Note.sample("unsorted", saveState: .saved(at: .minutes(1))))
        try await storage.save(contentsOf: [Note.sample("unsorted draft"), trashedCopy()])

        let list = try await currentList()

        #expect(list.unsortedCount == 2)
        #expect(list.drawers.map(\.noteCount) == [4, 0])
    }

    @Test func theListFollowsChangesToDrawersAndToNotes() async throws {
        var lists = storage.drawerLists().makeAsyncIterator()
        _ = try await lists.next(isolation: #isolation)

        try await storage.nameDrawer(id: work, name: "Office")
        let renamed = try await lists.next(isolation: #isolation)
        try await storage.save(Note.sample("saved", saveState: .saved(at: .minutes(1))))
        let saved = try await lists.next(isolation: #isolation)

        #expect(renamed?.drawers.map(\.name) == ["Office", "Travel"])
        #expect(saved?.unsortedCount == 1)
    }

    @Test func deletingADrawerMovesItsNotesToUnsortedAndChangesNothingElseInThem() async throws {
        let kept = Note.sample(
            "Emoji 👩🏽‍💻 and combining e\u{301}\r\n", cursor: 4, modifiedAt: .minutes(2), title: "Kept",
            saveState: .saved(at: .minutes(3)))
        let trashed = trashedCopy()
        let elsewhere = Note.sample("elsewhere", saveState: .saved(at: .minutes(1)))
        try await storage.save(contentsOf: [kept, trashed, elsewhere])
        try await file([kept, trashed], in: work)
        try await file([elsewhere], in: travel)

        try await storage.deleteDrawer(id: work)

        let list = try await currentList()
        #expect(
            list
                == DrawerList(
                    unsortedCount: 1, drawers: [DrawerSummary(id: travel, name: "Travel", noteCount: 1)]))
        let stored = try #require(try await storage.note(id: kept.id))
        expectTextDatesAndSavedStateUnchanged(stored, kept)
        #expect(stored.title == kept.title)
        #expect(try await storage.drawer(of: trashed.id) == .unsorted)
        #expect(try await storage.note(id: trashed.id)?.trashState == trashed.trashState)
        #expect(try await storage.results("emoji").found.map(\.id) == [kept.id])
    }

    @Test func savingANoteAgainLeavesItInItsDrawer() async throws {
        var note = Note.sample("first", saveState: .saved(at: .minutes(1)))
        try await storage.save(note)
        try await file([note], in: work)

        note.text = "second"
        try await storage.save(note)

        #expect(try await storage.drawer(of: note.id) == .drawer(work))
    }

    @Test func savingANoteInADrawerStoresTheNoteAndWhereItWentTogetherOrNotAtAll() async throws {
        let draft = Note.sample("draft")
        try await storage.save(draft)

        try await storage.save(draft.saved(title: "Filed", now: .minutes(1)), in: .drawer(work))
        #expect(try await storage.drawer(of: draft.id) == .drawer(work))
        #expect(try await storage.note(id: draft.id)?.title == "Filed")

        let gone = NoteDrawer.drawer(DrawerID(rawValue: UUID()))
        await #expect(throws: NoteStorageError.self) {
            try await storage.save(draft.saved(title: "Lost", now: .minutes(2)), in: gone)
        }
        #expect(try await storage.drawer(of: draft.id) == .drawer(work))
        #expect(try await storage.note(id: draft.id)?.title == "Filed")
    }

    @Test func anEmptyNoteIsRefusedByASaveInADrawerToo() async throws {
        let empty = Note.sample(" \n")

        await #expect(throws: NoteStorageError.emptyNote) { try await storage.save(empty, in: .drawer(work)) }

        #expect(try await storage.drawer(of: empty.id) == nil)
    }

    @Test func movingANoteChangesItsDrawerAndNothingElseAndMovesItBackToUnsorted() async throws {
        let note = Note.sample(
            "Emoji 👩🏽‍💻 and combining e\u{301}\r\n", cursor: 4, modifiedAt: .minutes(2), title: "Kept",
            saveState: .saved(at: .minutes(3)))
        try await storage.save(note)

        try await storage.move(id: note.id, to: .drawer(work))
        #expect(try await storage.drawer(of: note.id) == .drawer(work))
        let moved = try #require(try await storage.note(id: note.id))
        expectTextDatesAndSavedStateUnchanged(moved, note)
        #expect(moved.title == note.title)

        try await storage.move(id: note.id, to: .unsorted)
        #expect(try await storage.drawer(of: note.id) == .unsorted)
    }

    @Test func theListTheTrashAndSearchNameTheDrawerOfASavedNoteAndTheListFollowsItsRename() async throws {
        let listed = Note.sample("listed milk", saveState: .saved(at: .minutes(1)))
        let trashed = trashedCopy()
        try await storage.save(contentsOf: [listed, trashed])
        try await file([listed], in: work)
        try await file([trashed], in: travel)
        var summaries = storage.noteSummaries().makeAsyncIterator()
        var trash = storage.trashSummaries().makeAsyncIterator()

        #expect(try await summaries.next(isolation: #isolation)?.map(\.kind) == [.saved(in: .named("Work"))])
        #expect(try await trash.next(isolation: #isolation)?.map(\.summary.kind) == [.saved(in: .named("Travel"))])
        #expect(try await storage.results("milk").found.map(\.kind) == [.saved(in: .named("Work"))])

        try await storage.nameDrawer(id: work, name: "Office")
        #expect(try await summaries.next(isolation: #isolation)?.map(\.kind) == [.saved(in: .named("Office"))])
    }

    @Test func eachOpenDrawerHoldsItsNewestNotesAndDraftsOutsideTheTrashUpToItsLimitAndFollowsAMove() async throws {
        let filed = (1...3).map {
            Note.sample("filed \($0)", modifiedAt: .minutes(Double($0)), saveState: .saved(at: .minutes(9)))
        }
        let draft = Note.sample("draft", modifiedAt: .minutes(4))
        let trashed = trashedCopy()
        let elsewhere = Note.sample("elsewhere")
        try await storage.save(contentsOf: filed + [draft, trashed, elsewhere, Note.sample("unsorted")])
        try await file(filed + [draft, trashed], in: work)
        try await file([elsewhere], in: travel)
        var updates = storage.newestNotes(in: [.drawer(work): 3, .unsorted: 3]).makeAsyncIterator()

        let first = try #require(try await updates.next(isolation: #isolation))
        #expect(
            first.mapValues { $0.map(\.preview) } == [
                .drawer(work): ["draft", "filed 3", "filed 2"], .unsorted: ["unsorted"],
            ])

        try await storage.move(id: draft.id, to: .drawer(travel))
        let moved = try #require(try await updates.next(isolation: #isolation))
        #expect(moved[.drawer(work)]?.map(\.preview) == ["filed 3", "filed 2", "filed 1"])
    }

    @Test(arguments: [NoteDrawer.unsorted, .drawer(DrawerID(rawValue: UUID()))])
    func anOpenDrawerReadsOnlyTheNotesItShowsNotEveryNoteItHolds(drawer: NoteDrawer) async throws {
        let plan = try await database.read { db in
            let request = NoteSummaryRecord.newestFirst(in: drawer, limit: 3)
            let statement = try request.makePreparedRequest(db).statement
            return try Row.fetchAll(db, sql: "EXPLAIN QUERY PLAN \(statement.sql)", arguments: statement.arguments)
                .map { $0["detail"] as String }
        }

        #expect(
            plan.contains { $0.contains("index_note_on_drawerID_trashedAt_modifiedAt (drawerID=? AND trashedAt=?)") })
        #expect(!plan.contains { $0.contains("TEMP B-TREE FOR ORDER BY") }, "\(plan)")
    }

    private func trashedCopy() -> Note {
        Note.sample("trashed", saveState: .saved(at: .minutes(1)), trashState: .trashed(at: .minutes(2)))
    }

    private func file(_ notes: [Note], in drawer: DrawerID) async throws {
        for note in notes {
            try await storage.move(id: note.id, to: .drawer(drawer))
        }
    }

    private func currentList() async throws -> DrawerList {
        var lists = storage.drawerLists().makeAsyncIterator()
        let current = try await lists.next(isolation: #isolation)
        return try #require(current)
    }
}
