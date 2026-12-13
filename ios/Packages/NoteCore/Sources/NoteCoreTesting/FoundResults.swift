public import NoteCore

/// A search a test expected to find notes, which found none.
public struct NothingFound: Error {
    public let outcome: SearchOutcome
}

extension SearchOutcome {
    /// The results this outcome holds, for a test that expects notes found.
    public func results() throws -> SearchResults {
        guard case .found(let results) = self else {
            throw NothingFound(outcome: self)
        }
        return results
    }
}
