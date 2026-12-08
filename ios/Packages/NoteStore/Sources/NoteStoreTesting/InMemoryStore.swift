import GRDB
public import NoteStore

extension NoteDatabase {
    /// A store held in memory and migrated like the one on disk, for tests: nothing the app runs opens one.
    public static func openInMemory() throws(NoteDatabaseError) -> SQLiteNoteStorage {
        try reportingFailures { try migrated(DatabaseQueue(), by: migrator) }
    }
}
