import NoteCore
import NoteTelemetry
import Observation

@Observable
final class SearchModel {
    var typed = ""
    private(set) var shown = Search.off

    private let changes: ChangeQueue

    init(changes: ChangeQueue) {
        self.changes = changes
    }

    func readResults() async throws {
        let typed = typed
        guard !typed.isEmpty else {
            shown = .off
            return
        }
        if case .off = shown {
            shown = .reading
        }
        let read = try await changes.run { storage -> SearchRead in
            guard self.typed == typed else {
                return .superseded
            }
            return .searched(try await TimedOperation.searchQuery.measure { try await storage.search(typed) })
        }
        guard case .searched(let outcome) = read, self.typed == typed else {
            return
        }
        switch outcome {
        case .noWords:
            shown = .off
        case .noMatch:
            shown = .noMatch
        case .found(let results):
            shown = .found(results)
        }
    }

    func emptyField() {
        typed = ""
        shown = .off
    }
}

enum Search: Equatable {
    case off
    case reading
    case noMatch
    case found(SearchResults)
}

private enum SearchRead: Sendable {
    case superseded
    case searched(SearchOutcome)
}
