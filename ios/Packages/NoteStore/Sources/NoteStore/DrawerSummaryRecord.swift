import Foundation
import GRDB
import NoteCore

struct DrawerSummaryRecord: Decodable, FetchableRecord {
    let id: UUID
    let name: String
    let savedNoteCount: Int

    static let inOrder: SQLRequest<DrawerSummaryRecord> = """
        SELECT id, name, (
            SELECT count(*) FROM note
            WHERE \(NoteRecord.Columns.drawerID) = drawer.id AND \(NoteRecord.isSavedOutsideTheTrash)
        ) AS savedNoteCount
        FROM drawer
        ORDER BY position
        """

    var summary: DrawerSummary {
        DrawerSummary(id: DrawerID(rawValue: id), name: name, savedNoteCount: savedNoteCount)
    }
}
