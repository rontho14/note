import NoteCore

final class ChangeQueue {
    private let storage: any NoteStorage
    private var last = Task<Void, Never> {}

    init(storage: any NoteStorage) {
        self.storage = storage
    }

    func run<Value: Sendable, Failure: Error>(
        _ change: @escaping (any NoteStorage) async throws(Failure) -> Value
    ) async throws(Failure) -> Value {
        let previous = last
        let storage = storage
        let next = Task { () async -> Result<Value, Failure> in
            await previous.value
            do throws(Failure) {
                return .success(try await change(storage))
            } catch {
                return .failure(error)
            }
        }
        last = Task { _ = await next.value }
        return try await next.value.get()
    }

    func noteSummaries() -> any AsyncSequence<[NoteSummary], any Error> {
        storage.noteSummaries()
    }

    func newestNotes(in limits: [NoteDrawer: Int]) -> any AsyncSequence<[NoteDrawer: [NoteSummary]], any Error> {
        storage.newestNotes(in: limits)
    }

    func drawerLists() -> any AsyncSequence<DrawerList, any Error> {
        storage.drawerLists()
    }

    func trashSummaries() -> any AsyncSequence<[TrashedNoteSummary], any Error> {
        storage.trashSummaries()
    }
}
