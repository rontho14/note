import Foundation
import GRDB
import NoteCore

struct NoteRecord: Decodable, FetchableRecord, TableRecord {
    static let databaseTableName = "note"
    static let newestFirstOrder: SQL = "\(Columns.modifiedAt) DESC, id"
    static let mostRecentlyTrashedFirstOrder: SQL = "\(Columns.trashedAt) DESC, id"
    enum Columns {
        static let createdAt = Column("createdAt")
        static let modifiedAt = Column("modifiedAt")
        static let title = Column("title")
        static let savedAt = Column("savedAt")
        static let trashedAt = Column("trashedAt")
        static let drawerID = Column("drawerID")
        static let searchWord = Column("term")
    }

    static let isDraft: SQLExpression = Columns.savedAt == nil
    static let hasUnsavedEdits: SQLExpression = isDraft || Columns.modifiedAt > Columns.savedAt
    static let isOutsideTheTrash: SQLExpression = Columns.trashedAt == nil
    static let isInTheTrash: SQLExpression = Columns.trashedAt != nil

    static func isIn(_ drawer: NoteDrawer) -> SQLExpression {
        Columns.drawerID == drawer.databaseValue
    }

    static let drawerName: SQL = "(SELECT name FROM drawer WHERE drawer.id = \(Columns.drawerID))"

    static let searchIndex = Table("noteSearch")
    static let searchTokenizer: FTS5TokenizerDescriptor = .unicode61(diacritics: .remove)

    static let mergeSearchIndex: SQL = "INSERT INTO noteSearch (noteSearch) VALUES ('optimize')"

    private static let searchWords = Table("noteSearchWords")

    static func outsideTheTrash(matching terms: [SearchTerm]) -> QueryInterfaceRequest<NoteRecord> {
        filter(matchesSearch(terms) && isOutsideTheTrash)
    }

    static func newestOutsideTheTrash(
        matching terms: [SearchTerm], limit: Int
    ) -> QueryInterfaceRequest<FiledNoteRecord> {
        let newest = outsideTheTrash(matching: terms).order(literal: newestFirstOrder).limit(limit)
        return filter(newest.select(Column.rowID).contains(Column.rowID))
            .order(literal: newestFirstOrder)
            .annotated(with: drawerName.sqlExpression.forKey("drawerName"))
            .asRequest(of: FiledNoteRecord.self)
    }

    private static func matchesSearch(_ terms: [SearchTerm]) -> SQLExpression {
        let pattern = terms.map(\.pattern).joined(separator: " AND ")
        let match = SQL(sql: "\(searchIndex.tableName.quotedDatabaseIdentifier) MATCH ?", arguments: [pattern])
        return searchIndex.filter(match).select(Column.rowID).contains(Column.rowID)
    }

    static func searchWords(ofLengthIn lengths: ClosedRange<Int>) -> QueryInterfaceRequest<String> {
        searchWords.select(Columns.searchWord, as: String.self).filter(lengths.contains(length(Columns.searchWord)))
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
            title: title, saveState: savedAt.map(SaveState.saved(at:)) ?? .draft,
            trashState: trashedAt.map(TrashState.trashed(at:)) ?? .outside)
    }
}

struct FiledNoteRecord: FetchableRecord {
    let filed: FiledNote

    init(row: Row) throws {
        filed = FiledNote(
            note: try NoteRecord(row: row).note,
            drawer: DrawerLabel(drawerName: try row.decode(forColumn: "drawerName")))
    }
}

extension SaveState {
    var databaseValue: DatabaseValue {
        switch self {
        case .draft: .null
        case .saved(let at): at.databaseValue
        }
    }
}

extension TrashState {
    var databaseValue: DatabaseValue {
        switch self {
        case .outside: .null
        case .trashed(let at): at.databaseValue
        }
    }
}

extension NoteDrawer {
    var databaseValue: DatabaseValue {
        switch self {
        case .unsorted: .null
        case .drawer(let id): id.rawValue.databaseValue
        }
    }
}

extension DrawerLabel {
    init(drawerName: String?) {
        self = drawerName.map(DrawerLabel.named) ?? .unsorted
    }
}

extension SearchTerm {
    fileprivate var pattern: String {
        switch self {
        case .prefix(let word): "\(Self.quoted(word))*"
        case .anyOf(let close): "(\(close.words.map(Self.quoted).joined(separator: " OR ")))"
        }
    }

    private static func quoted(_ word: String) -> String {
        "\"\(word.replacing("\"", with: "\"\""))\""
    }
}
