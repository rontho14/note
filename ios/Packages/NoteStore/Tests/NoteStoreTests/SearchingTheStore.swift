import NoteCore
import NoteStore

/// A query a test expected words in, which the index's tokenizer split into none.
struct NoWordsInQuery: Error {
    let typed: String
}

extension SQLiteNoteStorage {
    /// The results of searching for `typed`, which has to hold a word.
    func results(_ typed: String) async throws -> SearchResults {
        switch try await search(typed) {
        case .found(let results):
            results
        case .noWords:
            throw NoWordsInQuery(typed: typed)
        }
    }
}
