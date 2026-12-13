import NoteCore
import Observation

/// What the search field holds, and what it found: the results of the latest query, kept while the next one reads. Each query reads once,
/// through the change queue, so it waits for every earlier change, such as the store leaving write started, and finds
/// the note just written.
@Observable
final class SearchModel {
    /// What the field holds, as typed. A query the field has moved past reads nothing once its turn comes, and shows
    /// nothing it read.
    var typed = ""
    private(set) var shown = Search.off

    private let changes: NoteChanges

    init(changes: NoteChanges) {
        self.changes = changes
    }

    /// Reads the notes that match what the field holds once every earlier change has finished, unless the field has
    /// moved on by then. An empty field shows the list at once, and so does one the store finds no word in.
    func readResults() async throws {
        let typed = typed
        guard !typed.isEmpty else {
            shown = .off
            return
        }
        if case .off = shown {
            shown = .on(.reading)
        }
        let read = try await changes.run { storage -> SearchRead in
            guard self.typed == typed else {
                return .superseded
            }
            return .searched(try await storage.search(typed))
        }
        guard case .searched(let outcome) = read, self.typed == typed else {
            return
        }
        switch outcome {
        case .noWords:
            shown = .off
        case .found(let results):
            shown = .on(.read(results))
        }
    }

    /// Empties the field, which shows the list again.
    func emptyField() {
        typed = ""
        shown = .off
    }
}

/// The notes screen's search: off, so the list shows, or on, with the results of the latest query read.
enum Search: Equatable {
    case off
    case on(StoreRead<SearchResults>)
}

/// What one query's turn in the change queue gave: nothing, since the field had moved on, or what the store gave.
private enum SearchRead: Sendable {
    case superseded
    case searched(SearchOutcome)
}
