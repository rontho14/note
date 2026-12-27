import Foundation
import GRDB
import NoteCore

struct DrawerSummaryRecord: Decodable, FetchableRecord {
    let id: UUID
    let name: String
    let noteCount: Int

    static let inOrder: SQLRequest<DrawerSummaryRecord> = """
        SELECT id, name, (
            SELECT count(*) FROM note
            WHERE \(NoteRecord.Columns.drawerID) = drawer.id AND \(NoteRecord.isOutsideTheTrash)
        ) AS noteCount
        FROM drawer
        ORDER BY position
        """

    var summary: DrawerSummary {
        DrawerSummary(id: DrawerID(rawValue: id), name: name, noteCount: noteCount)
    }
}
