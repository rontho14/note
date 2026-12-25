public import NoteCore

public struct NothingFound: Error {
    public let outcome: SearchOutcome
}

extension SearchOutcome {
    public init(readFromUnsorted notes: [Note], terms: [SearchTerm]) {
        self.init(read: notes.map { FiledNote(note: $0, drawer: .unsorted) }, terms: terms)
    }

    public func results() throws -> SearchResults {
        guard case .found(let results) = self else {
            throw NothingFound(outcome: self)
        }
        return results
    }
}
