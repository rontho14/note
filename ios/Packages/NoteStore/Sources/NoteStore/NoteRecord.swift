import Foundation
import GRDB
import NoteCore

struct NoteRecord: Decodable, FetchableRecord, TableRecord {
    static let databaseTableName = "note"
    /// Newest first, and in id order when two notes were modified at once, so every query agrees on which is newest.
    static let newestFirstOrder: SQL = "\(Columns.modifiedAt) DESC, id"
    /// The most recently trashed first, and in id order when two notes went to the trash at once.
    static let mostRecentlyTrashedFirstOrder: SQL = "\(Columns.trashedAt) DESC, id"
    /// The columns queries filter or change by name.
    enum Columns {
        static let modifiedAt = Column("modifiedAt")
        static let title = Column("title")
        static let savedAt = Column("savedAt")
        static let trashedAt = Column("trashedAt")
    }

    static let isDraft: SQLExpression = Columns.savedAt == nil
    static let hasUnsavedEdits: SQLExpression = isDraft || Columns.modifiedAt > Columns.savedAt
    static let isOutsideTheTrash: SQLExpression = Columns.trashedAt == nil
    static let isInTheTrash: SQLExpression = Columns.trashedAt != nil

    /// The search index: an FTS5 table over each note's `title` and `text`, which `v4` keeps in step with `note` by
    /// rowid.
    private static let searchIndex = Table("noteSearch")
    /// The tokenizer `v4` built the index with, which splits and folds what is typed the same way. A shipped migration
    /// keeps its own spelling of it.
    static let searchTokenizer: FTS5TokenizerDescriptor = .unicode61(diacritics: .remove)

    /// A note whose title or text holds, for each of `words`, a word that starts with it. Each word is quoted, so FTS5
    /// reads it as a word and never as query syntax. The index's rowids are `note`'s, so no join brings its columns
    /// into the query.
    static func matchesSearch(allPrefixesOf words: [String]) -> SQLExpression {
        let pattern = words.map { "\"\($0.replacing("\"", with: "\"\""))\"*" }.joined(separator: " ")
        let match = SQL(sql: "\(searchIndex.tableName.quotedDatabaseIdentifier) MATCH ?", arguments: [pattern])
        return searchIndex.filter(match).select(Column.rowID).contains(Column.rowID)
    }

    let id: UUID
    let text: String
    let cursor: Int
    let createdAt: Date
    let modifiedAt: Date
    let title: String?
    let savedAt: Date?
    let trashedAt: Date?

    var note: Note {
        Note(
            id: NoteID(rawValue: id), text: text, cursor: cursor, createdAt: createdAt, modifiedAt: modifiedAt,
            title: title, savedAt: savedAt, trashedAt: trashedAt)
    }
}
