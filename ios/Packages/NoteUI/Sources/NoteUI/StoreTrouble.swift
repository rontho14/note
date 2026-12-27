import NoteCore
import Observation

@Observable
final class StoreTrouble {
    private var failedTap = Showing<StoreNotice>.hidden
    private var failedUpkeep: [StoreUpkeep: Failure] = [:]

    var notice: Showing<StoreNotice> {
        if case .shown = failedTap {
            return failedTap
        }
        for upkeep in StoreUpkeep.allCases {
            if let failure = failedUpkeep[upkeep] {
                return .shown(StoreNotice(failed: upkeep.failed, error: failure.error))
            }
        }
        return .hidden
    }

    func startTap(_ failed: StoreNotice.Failed, _ body: @escaping () async throws -> Void) {
        Task { await runTap(failed, body) }
    }

    func runTap(_ failed: StoreNotice.Failed, _ body: () async throws -> Void) async {
        failedTap = .hidden
        do {
            try await body()
        } catch {
            failedTap = .shown(StoreNotice(failed: failed, error: NoteStorageError(error)))
        }
    }

    func startUpkeep(_ upkeep: StoreUpkeep, _ body: @escaping () async throws -> Void) {
        Task { await runUpkeep(upkeep, body) }
    }

    func runUpkeep(_ upkeep: StoreUpkeep, _ body: @escaping () async throws -> Void) async {
        do {
            try await body()
            if failedUpkeep.keys.contains(upkeep) {
                failedUpkeep.removeValue(forKey: upkeep)
            }
        } catch {
            failedUpkeep[upkeep] = Failure(error: NoteStorageError(error), body: body)
        }
    }

    func respond(to notice: StoreNotice) {
        switch notice.remedy {
        case .dismiss: failedTap = .hidden
        case .tryAgain: tryUpkeepAgain()
        }
    }

    private func tryUpkeepAgain() {
        let failed = failedUpkeep
        failedUpkeep = [:]
        for (upkeep, failure) in failed {
            startUpkeep(upkeep, failure.body)
        }
    }

    private struct Failure {
        let error: NoteStorageError
        let body: () async throws -> Void
    }
}

enum StoreUpkeep: CaseIterable {
    case reopen, list, drawers, openDrawers, trash, search, purge

    fileprivate var failed: StoreNotice.Failed {
        switch self {
        case .reopen, .list, .drawers, .openDrawers, .trash, .search: .reading
        case .purge: .purging
        }
    }
}

struct StoreNotice: Equatable {
    enum Failed {
        case saving, changing, opening, reading, purging
    }

    enum Remedy {
        case tryAgain, dismiss
    }

    let failed: Failed
    let error: NoteStorageError

    var remedy: Remedy {
        switch failed {
        case .saving, .reading, .purging: .tryAgain
        case .changing, .opening: .dismiss
        }
    }

    var text: String {
        switch failed {
        case .saving: "Not saved. \(error.reason)"
        case .changing: "Nothing changed. \(error.reason)"
        case .opening: "Can't open the note. \(error.reason)"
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
