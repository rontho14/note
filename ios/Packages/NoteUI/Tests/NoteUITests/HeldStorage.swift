import Foundation
import NoteCore

actor HeldStorage: NoteStorage {
    enum Call {
        case saves
        case searches
        case listChanges
    }

    private let wrapped: any NoteStorage
    private var holding: Set<Call> = []
    private var failing: [Call: NoteStorageError] = [:]
    private var held: [CheckedContinuation<Void, Never>] = []
    private let (arrivals, arrived) = AsyncStream.makeStream(of: Void.self)
    private(set) var searched: [String] = []

    init(_ wrapped: any NoteStorage) {
        self.wrapped = wrapped
    }

    func hold(_ calls: Call) {
        holding.insert(calls)
    }

    func waitForAHeldCall() async {
        var iterator = arrivals.makeAsyncIterator()
        _ = await iterator.next()
    }

    func release() {
        holding.removeAll()
        for call in held {
            call.resume()
        }
        held.removeAll()
    }

    func fail(_ calls: Call, with error: NoteStorageError) {
        failing[calls] = error
    }

    func recover() {
        failing.removeAll()
    }

    func save(contentsOf notes: [Note]) async throws {
        await waitIfHolding(.saves)
        try failIfAsked(.saves)
        try await wrapped.save(contentsOf: notes)
    }

    func save(_ note: Note, in drawer: NoteDrawer) async throws {
        await waitIfHolding(.saves)
        try failIfAsked(.saves)
        try await wrapped.save(note, in: drawer)
    }

    func search(_ typed: String) async throws -> SearchOutcome {
        searched.append(typed)
        await waitIfHolding(.searches)
        return try await wrapped.search(typed)
    }

    private func waitIfHolding(_ call: Call) async {
        if holding.contains(call) {
            await withCheckedContinuation { continuation in
                held.append(continuation)
                arrived.yield()
            }
        }
    }

    private func failIfAsked(_ call: Call) throws {
        if let error = failing[call] {
            throw error
        }
    }

    func note(id: NoteID) async throws -> Note? {
        try await wrapped.note(id: id)
    }

    func deletePermanently(id: NoteID) async throws {
        try await wrapped.deletePermanently(id: id)
    }

    func moveToTrash(id: NoteID, now: Date) async throws {
        try failIfAsked(.listChanges)
        try await wrapped.moveToTrash(id: id, now: now)
    }

    func restoreFromTrash(id: NoteID) async throws {
        try failIfAsked(.listChanges)
        try await wrapped.restoreFromTrash(id: id)
    }

    func rename(id: NoteID, title: String?) async throws {
        try failIfAsked(.listChanges)
        try await wrapped.rename(id: id, title: title)
    }

    func drawer(of id: NoteID) async throws -> NoteDrawer? {
        try await wrapped.drawer(of: id)
    }

    func move(id: NoteID, to drawer: NoteDrawer) async throws {
        try failIfAsked(.listChanges)
        try await wrapped.move(id: id, to: drawer)
    }

    func mostRecentUnsavedNote(modifiedAfter cutoff: Date) async throws -> Note? {
        try await wrapped.mostRecentUnsavedNote(modifiedAfter: cutoff)
    }

    nonisolated func noteSummaries() -> any AsyncSequence<[NoteSummary], any Error> {
        wrapped.noteSummaries()
    }

    nonisolated func newestNotes(
        in limits: [NoteDrawer: Int]
    ) -> any AsyncSequence<[NoteDrawer: [NoteSummary]], any Error> {
        wrapped.newestNotes(in: limits)
    }

    nonisolated func trashSummaries() -> any AsyncSequence<[TrashedNoteSummary], any Error> {
        wrapped.trashSummaries()
    }

    func purgeTrash(trashedBefore cutoff: Date) async throws {
        try await wrapped.purgeTrash(trashedBefore: cutoff)
    }

    nonisolated func drawerLists() -> any AsyncSequence<DrawerList, any Error> {
        wrapped.drawerLists()
    }

    func nameDrawer(id: DrawerID, name: String) async throws {
        await waitIfHolding(.listChanges)
        try failIfAsked(.listChanges)
        try await wrapped.nameDrawer(id: id, name: name)
    }

    func orderDrawers(_ ids: [DrawerID]) async throws {
        await waitIfHolding(.listChanges)
        try failIfAsked(.listChanges)
        try await wrapped.orderDrawers(ids)
    }

    func deleteDrawer(id: DrawerID) async throws {
        try failIfAsked(.listChanges)
        try await wrapped.deleteDrawer(id: id)
    }
}
