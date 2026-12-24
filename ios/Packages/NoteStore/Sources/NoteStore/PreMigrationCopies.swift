package import Foundation
import GRDB

package enum PreMigrationCopies: Sendable {
    case neverMade
    case beside(URL)

    func makeOneIfMigrationsArePending(of pool: DatabasePool, migrator: DatabaseMigrator) throws {
        guard case .beside(let database) = self,
            let firstPending = try pool.read({ try Self.firstPendingMigration(in: $0, migrator: migrator) })
        else {
            return
        }
        let fileManager = FileManager.default
        let copy = Self.copy(of: database, before: firstPending)
        let unfinishedCopy = copy.appendingPathExtension("unfinished")

        if fileManager.fileExists(atPath: unfinishedCopy.path) {
            try fileManager.removeItem(at: unfinishedCopy)
        }
        try pool.backup(to: DatabaseQueue(path: unfinishedCopy.path))
        for olderCopy in try files() where olderCopy.lastPathComponent != unfinishedCopy.lastPathComponent {
            try fileManager.removeItem(at: olderCopy)
        }
        try fileManager.moveItem(at: unfinishedCopy, to: copy)
    }

    static func copy(of database: URL, before migration: String) -> URL {
        CopyNames(database: database).copy(before: migration)
    }

    func removeAny(madeAfter date: Date) throws {
        for copy in try files() {
            let attributes = try FileManager.default.attributesOfItem(atPath: copy.path)
            if case let madeAt as Date = attributes[.modificationDate], madeAt < date {
                continue
            }
            try FileManager.default.removeItem(at: copy)
        }
    }

    private func files() throws -> [URL] {
        switch self {
        case .neverMade:
            return []
        case .beside(let database):
            let names = CopyNames(database: database)
            return try FileManager.default.contentsOfDirectory(atPath: names.folder.path)
                .filter(names.isCopy).sorted().map { names.folder.appending(path: $0) }
        }
    }

    private static func firstPendingMigration(in db: Database, migrator: DatabaseMigrator) throws -> String? {
        let applied = try migrator.appliedIdentifiers(db)
        guard !applied.isEmpty else {
            return nil
        }
        return migrator.migrations.first { !applied.contains($0) }
    }
}

private struct CopyNames {
    let folder: URL
    private let prefix: String
    private let pathExtension: String

    init(database: URL) {
        folder = database.deletingLastPathComponent()
        prefix = "\(database.deletingPathExtension().lastPathComponent).before-"
        pathExtension = database.pathExtension
    }

    func copy(before migration: String) -> URL {
        folder.appending(path: "\(prefix)\(migration).\(pathExtension)")
    }

    func isCopy(_ name: String) -> Bool {
        name.hasPrefix(prefix)
    }
}
