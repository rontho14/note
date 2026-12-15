import NoteCore

final class ChangeQueue {
    private let storage: any NoteStorage
    private var last = Task<Void, Never> {}

    init(storage: any NoteStorage) {
        self.storage = storage
    }

    func run<Result: Sendable>(_ change: @escaping (any NoteStorage) async throws -> Result) async throws -> Result {
        let previous = last
        let storage = storage
        let next = Task {
            await previous.value
            return try await change(storage)
        }
        last = Task { _ = await next.result }
        return try await next.value
    }

    func noteSummaries() -> any AsyncSequence<[NoteSummary], any Error> {
        storage.noteSummaries()
    }

    func savedNoteCounts() -> any AsyncSequence<Int, any Error> {
        storage.savedNoteCounts()
    }

    func trashSummaries() -> any AsyncSequence<[TrashedNoteSummary], any Error> {
        storage.trashSummaries()
    }
}
