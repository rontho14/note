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

    @Test func eachDrawerCountsItsSavedNotesOutsideTheTrashAndUnsortedCountsTheRest() async throws {
        let filed = (1...3).map { Note.sample("filed \($0)", saveState: .saved(at: .minutes(1))) }
        let draft = Note.sample("draft")
        let trashed = trashedCopy()
        try await storage.save(contentsOf: filed + [draft, trashed])
        try await file(filed + [draft, trashed], in: work)
        try await storage.save(Note.sample("unsorted", saveState: .saved(at: .minutes(1))))
        try await storage.save(contentsOf: [Note.sample("unsorted draft"), trashedCopy()])

        let list = try await currentList()

        #expect(list.unsortedCount == 1)
        #expect(list.drawers.map(\.savedNoteCount) == [3, 0])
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
                    unsortedCount: 1, drawers: [DrawerSummary(id: travel, name: "Travel", savedNoteCount: 1)]))
        let stored = try #require(try await storage.note(id: kept.id))
        expectTextDatesAndSavedStateUnchanged(stored, kept)
        #expect(stored.title == kept.title)
        #expect(try await drawer(of: trashed) == nil)
        #expect(try await storage.note(id: trashed.id)?.trashState == trashed.trashState)
        #expect(try await storage.results("emoji").found.map(\.id) == [kept.id])
    }

    @Test func savingANoteAgainLeavesItInItsDrawer() async throws {
        var note = Note.sample("first", saveState: .saved(at: .minutes(1)))
        try await storage.save(note)
        try await file([note], in: work)

        note.text = "second"
        try await storage.save(note)

        #expect(try await drawer(of: note) == work.rawValue)
    }

    private func trashedCopy() -> Note {
        Note.sample("trashed", saveState: .saved(at: .minutes(1)), trashState: .trashed(at: .minutes(2)))
    }

    private func file(_ notes: [Note], in drawer: DrawerID) async throws {
        try await database.write { db in
            for note in notes {
                try db.execute(
                    literal: "UPDATE note SET drawerID = \(drawer.rawValue) WHERE id = \(note.id.rawValue)")
            }
        }
    }

    private func drawer(of note: Note) async throws -> UUID? {
        try await database.read { db in
            try SQLRequest<UUID>(literal: "SELECT drawerID FROM note WHERE id = \(note.id.rawValue)").fetchOne(db)
        }
    }

    private func currentList() async throws -> DrawerList {
        var lists = storage.drawerLists().makeAsyncIterator()
        let current = try await lists.next(isolation: #isolation)
        return try #require(current)
    }
}
