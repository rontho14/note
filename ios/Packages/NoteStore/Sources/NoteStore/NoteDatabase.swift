public import Foundation
package import GRDB
public import NoteCore

public enum NoteDatabase {
    private static let pauseBeforeRetry: TimeInterval = 0.2

    public static func defaultLocation(fileManager: FileManager) throws(NoteStorageError) -> URL {
        try reportingFailures {
            let location = location(
                inApplicationSupport: try fileManager.url(
                    for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false))
            try fileManager.createDirectory(
                at: location.deletingLastPathComponent(), withIntermediateDirectories: true)
            return location
        }
    }

    package static func location(inApplicationSupport folder: URL) -> URL {
        folder.appending(components: "Note", "notes.sqlite")
    }

    public static func openOnDisk(at url: URL) throws(NoteStorageError) -> SQLiteNoteStorage {
        try openOnDisk(migrator: migrator) { try DatabasePool(path: url.path, configuration: leavingNoCopies) }
    }

    public static func filesHoldingNotes(at url: URL) -> [URL] {
        let copies = migrator.migrations.map { PreMigrationCopies.copy(of: url, before: $0) }
        return ([url, URL(filePath: url.path + "-wal")] + copies)
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    static var leavingNoCopies: Configuration {
        var configuration = Configuration()
        configuration.prepareDatabase { db in
            try db.execute(sql: "PRAGMA secure_delete = ON")
            try db.execute(sql: "PRAGMA temp_store = MEMORY")
        }
        return configuration
    }

    static func openOnDisk(
        migrator: DatabaseMigrator, connect: () throws -> DatabasePool
    ) throws(NoteStorageError) -> SQLiteNoteStorage {
        try reportingFailures {
            let pool = try connectRetryingOnce(connect)
            let copies = PreMigrationCopies.beside(URL(filePath: pool.path))
            try copies.makeOneIfMigrationsArePending(of: pool, migrator: migrator)
            return try migrated(pool, by: migrator, copies: copies)
        }
    }

    package static func migrated(
        _ writer: some DatabaseWriter, by migrator: DatabaseMigrator, copies: PreMigrationCopies
    ) throws -> SQLiteNoteStorage {
        try migrator.migrate(writer)
        return SQLiteNoteStorage(writer: writer, copies: copies)
    }

    private static func connectRetryingOnce(_ connect: () throws -> DatabasePool) throws -> DatabasePool {
        do {
            return try connect()
        } catch {
            Thread.sleep(forTimeInterval: pauseBeforeRetry)
            return try connect()
        }
    }

    package static func reportingFailures<Result>(
        _ body: () throws -> Result
    ) throws(NoteStorageError) -> Result {
        do {
            return try body()
        } catch {
            throw failure(from: error)
        }
    }

    static func reportingFailuresAsync<Result>(
        _ body: () async throws -> Result
    ) async throws(NoteStorageError) -> Result {
        do {
            return try await body()
        } catch {
            throw failure(from: error)
        }
    }

    private static func failure(from error: any Error) -> NoteStorageError {
        guard let error = error as? DatabaseError else {
            return NoteStorageError(error)
        }
        return error.resultCode == .SQLITE_FULL
            ? .phoneIsFull : .sqlite(resultCode: error.extendedResultCode.rawValue)
    }
}
