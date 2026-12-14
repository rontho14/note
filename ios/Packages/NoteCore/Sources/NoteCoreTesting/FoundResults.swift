public import NoteCore

public struct NothingFound: Error {
    public let outcome: SearchOutcome
}

extension SearchOutcome {
    public func results() throws -> SearchResults {
        guard case .found(let results) = self else {
            throw NothingFound(outcome: self)
        }
        return results
    }
}
