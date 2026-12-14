import GRDB
public import NoteStore

extension NoteDatabase {
    public static func openInMemory() throws(NoteDatabaseError) -> SQLiteNoteStorage {
        try reportingFailures { try migrated(DatabaseQueue(), by: migrator) }
    }
}
