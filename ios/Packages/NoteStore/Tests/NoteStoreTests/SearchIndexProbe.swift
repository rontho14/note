import Foundation
import GRDB

extension Database {
    /// The ids of the notes the search index finds for `word`, read straight from the index.
    func noteIDsIndexed(under word: String) throws -> [UUID] {
        try UUID.fetchAll(
            self,
            sql: "SELECT id FROM note WHERE rowid IN (SELECT rowid FROM noteSearch WHERE noteSearch MATCH ?)",
            arguments: [word]
        )
    }
}
