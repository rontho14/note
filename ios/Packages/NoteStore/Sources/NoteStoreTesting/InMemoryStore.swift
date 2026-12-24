import GRDB
public import NoteCore
public import NoteStore

extension NoteDatabase {
    public static func openInMemory() throws(NoteStorageError) -> SQLiteNoteStorage {
        try reportingFailures { try migrated(DatabaseQueue(), by: migrator, copies: .neverMade) }
    }
}
