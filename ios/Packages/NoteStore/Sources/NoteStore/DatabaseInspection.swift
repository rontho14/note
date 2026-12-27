package import Foundation
import GRDB
package import NoteCore

package enum DatabaseInspectionError: Error, Equatable, CustomStringConvertible {
    case unknownMigrations([String])

    package var description: String {
        switch self {
        case .unknownMigrations(let names): "migrations this build doesn't know: \(names.joined(separator: ", "))"
        }
    }
}

package enum InvariantViolation: Equatable, Sendable, CustomStringConvertible {
    case emptyNote(NoteID)
    case notIndexed(NoteID)
    case indexedWithNoNote(rowID: Int64)
    case inNoDrawer(NoteID)

    private var rule: String {
        switch self {
        case .emptyNote: "an empty note is never stored"
        case .notIndexed, .indexedWithNoNote: "the search index holds one entry for each stored note"
        case .inNoDrawer: "each note is in Unsorted or in one drawer that exists"
        }
    }

    package var description: String {
        switch self {
        case .emptyNote(let id): "\(rule): \(id.rawValue.uuidString)"
        case .notIndexed(let id): "\(rule): \(id.rawValue.uuidString) has no entry"
        case .indexedWithNoNote(let rowID): "\(rule): the entry for row \(rowID) has no note"
        case .inNoDrawer(let id): "\(rule): \(id.rawValue.uuidString)"
        }
    }
}

extension NoteDatabase {
    package static func invariantViolations(inDatabaseAt url: URL) async throws -> [InvariantViolation] {
        var configuration = Configuration()
        configuration.readonly = true
        return try await DatabaseQueue(path: url.path, configuration: configuration).read { db in
            let unknownMigrations = try migrator.appliedIdentifiers(db).subtracting(migrator.migrations).sorted()
            guard unknownMigrations.isEmpty else {
                throw DatabaseInspectionError.unknownMigrations(unknownMigrations)
            }
            let emptyNotes = try NoteRecord.fetchCursor(db).map(\.note).filter(\.isEmpty).map(\.id)
            let notIndexed = try NoteRecord.notIndexed.fetchAll(db).map(\.id)
            let indexedWithNoNote = try NoteRecord.searchIndexEntriesWithNoNote.fetchAll(db)
            let inNoDrawer = try NoteRecord.inNoDrawer.fetchAll(db)
            return try Array(emptyNotes.map(InvariantViolation.emptyNote))
                + notIndexed.map { .notIndexed(NoteID(rawValue: $0)) }
                + indexedWithNoNote.map(InvariantViolation.indexedWithNoNote)
                + inNoDrawer.map { .inNoDrawer(NoteID(rawValue: $0)) }
        }
    }
}

extension NoteRecord {
    private static let searchIndexEntries = Table(searchIndex.tableName + "_docsize")

    fileprivate static var notIndexed: QueryInterfaceRequest<NoteRecord> {
        filter(!searchIndexEntries.select(Column.rowID).contains(Column.rowID))
    }

    fileprivate static var inNoDrawer: QueryInterfaceRequest<UUID> {
        select(Column("id"), as: UUID.self)
            .filter(!isIn(.unsorted) && !Table("drawer").select(Column("id")).contains(Columns.drawerID))
    }

    fileprivate static var searchIndexEntriesWithNoNote: QueryInterfaceRequest<Int64> {
        searchIndexEntries.select(Column.rowID, as: Int64.self).filter(!select(Column.rowID).contains(Column.rowID))
    }
}
