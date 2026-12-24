import NoteCore
import Observation

@Observable
final class StoreTrouble {
    private var failures: [StoreWork: Failure] = [:]

    var notice: Showing<StoreNotice> {
        for work in StoreWork.allCases {
            if let failure = failures[work] {
                return .shown(StoreNotice(failed: work.kind, error: failure.error))
            }
        }
        return .hidden
    }

    func start(_ work: StoreWork, _ body: @escaping () async throws -> Void) {
        Task { await run(work, body) }
    }

    func run(_ work: StoreWork, _ body: @escaping () async throws -> Void) async {
        do {
            try await body()
            if failures.keys.contains(work) {
                failures.removeValue(forKey: work)
            }
        } catch {
            failures[work] = Failure(error: NoteStorageError(error), body: body)
        }
    }

    func tryAgain() {
        let failed = failures
        failures = [:]
        for (work, failure) in failed {
            start(work, failure.body)
        }
    }

    private struct Failure {
        let error: NoteStorageError
        let body: () async throws -> Void
    }
}

enum StoreWork: CaseIterable {
    case change, open, reopen, list, count, trash, search, purge

    fileprivate var kind: StoreNotice.Kind {
        switch self {
        case .change: .changing
        case .open, .reopen, .list, .count, .trash, .search: .reading
        case .purge: .purging
        }
    }
}

struct StoreNotice: Equatable {
    enum Kind {
        case saving, changing, reading, purging
    }

    let failed: Kind
    let error: NoteStorageError

    var text: String {
        switch failed {
        case .saving: "Not saved. \(error.reason)"
        case .changing: "Nothing changed. \(error.reason)"
        case .reading: "Can't read the notes. \(error.reason)"
        case .purging: "Can't empty the old trash. \(error.reason)"
        }
    }
}

extension NoteStorageError {
    var reason: String {
        switch self {
        case .emptyNote: "The note is empty."
        case .phoneIsFull: "This iPhone is full."
        case .sqlite(let resultCode): "SQLite error \(resultCode)."
        case .system(let domain, let code): "\(domain) error \(code)."
        }
    }
}
