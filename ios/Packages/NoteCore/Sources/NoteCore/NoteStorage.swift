public import Foundation

public enum NoteStorageError: Error, Equatable {
    case emptyNote
}

public protocol NoteStorage: Sendable {
    func save(contentsOf notes: [Note]) async throws
    func note(id: NoteID) async throws -> Note?
    func deletePermanently(id: NoteID) async throws
    func moveToTrash(id: NoteID, now: Date) async throws
    func restoreFromTrash(id: NoteID) async throws
    func rename(id: NoteID, title: String?) async throws
    func mostRecentUnsavedNote(modifiedAfter cutoff: Date) async throws -> Note?
    func noteSummaries() -> any AsyncSequence<[NoteSummary], any Error>
    func savedNoteCounts() -> any AsyncSequence<Int, any Error>
    func trashSummaries() -> any AsyncSequence<[TrashedNoteSummary], any Error>
    func purgeTrash(trashedBefore cutoff: Date) async throws
    func search(_ typed: String) async throws -> SearchOutcome
}

extension NoteStorage {
    public func save(_ note: Note) async throws {
        try await save(contentsOf: [note])
    }
}
