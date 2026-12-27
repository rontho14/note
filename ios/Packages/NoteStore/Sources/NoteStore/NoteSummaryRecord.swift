import Foundation
import GRDB
import NoteCore

struct NoteSummaryRecord: Decodable, FetchableRecord {
    let id: UUID
    let textStart: String
    let modifiedAt: Date
    let title: String?
    let isDraft: Bool
    let drawerName: String?

    private static let whitespace = String(
        String.UnicodeScalarView((0...0x10FFFF).compactMap(Unicode.Scalar.init).filter(\.properties.isWhitespace)))

    static let columns: SQL = """
        id, substr(ltrim(text, \(whitespace)), 1, \(NoteSummary.textStartLength)) AS textStart, modifiedAt, title,
            \(NoteRecord.isDraft) AS isDraft, \(NoteRecord.drawerName) AS drawerName
        """

    static let newestFirst: SQLRequest<NoteSummaryRecord> = """
        SELECT \(columns)
        FROM note
        WHERE \(NoteRecord.isOutsideTheTrash)
        ORDER BY \(NoteRecord.newestFirstOrder)
        """

    static func newestFirst(in drawer: NoteDrawer, limit: Int) -> SQLRequest<NoteSummaryRecord> {
        """
        SELECT \(columns)
        FROM note
        WHERE \(NoteRecord.isIn(drawer)) AND \(NoteRecord.isOutsideTheTrash)
        ORDER BY \(NoteRecord.newestFirstOrder)
        LIMIT \(limit)
        """
    }

    var summary: NoteSummary {
        NoteSummary(
            id: NoteID(rawValue: id), textStart: textStart, title: title, modifiedAt: modifiedAt,
            kind: NoteSummary.Kind(isDraft: isDraft, drawer: DrawerLabel(drawerName: drawerName)))
    }
}

struct TrashedNoteSummaryRecord: FetchableRecord {
    let summary: TrashedNoteSummary

    static let mostRecentlyTrashedFirst: SQLRequest<TrashedNoteSummaryRecord> = """
        SELECT \(NoteSummaryRecord.columns), \(NoteRecord.Columns.trashedAt)
        FROM note
        WHERE \(NoteRecord.isInTheTrash)
        ORDER BY \(NoteRecord.mostRecentlyTrashedFirstOrder)
        """

    init(row: Row) throws {
        summary = TrashedNoteSummary(
            summary: try NoteSummaryRecord(row: row).summary,
            trashedAt: try row.decode(forColumn: NoteRecord.Columns.trashedAt))
    }
}
