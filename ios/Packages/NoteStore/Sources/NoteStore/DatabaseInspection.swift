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

/// A stored state the app must never leave in its database, named by the rule it breaks.
package enum InvariantViolation: Equatable, Sendable, CustomStringConvertible {
    /// A stored note with no visible character.
    case emptyNote(NoteID)
    /// A stored note with no entry in the search index, so search can't find it.
    case notIndexed(NoteID)
    /// A search index entry for the row `rowID`, which holds no note.
    case indexedWithNoNote(rowID: Int64)

    /// The rule the violation breaks, as CLAUDE.md states it.
    private var rule: String {
        switch self {
        case .emptyNote: "an empty note is never stored"
        case .notIndexed, .indexedWithNoNote: "the search index holds one entry for each stored note"
        }
    }

    package var description: String {
        switch self {
        case .emptyNote(let id): "\(rule): \(id.rawValue.uuidString)"
        case .notIndexed(let id): "\(rule): \(id.rawValue.uuidString) has no entry"
        case .indexedWithNoNote(let rowID): "\(rule): the entry for row \(rowID) has no note"
        }
    }
}

extension NoteDatabase {
    /// Every invariant the database at `url` breaks, read without writing to it or creating it. The database must be
    /// one the app has migrated to this build's latest version; one written by a newer build is refused.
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
            return try Array(emptyNotes.map(InvariantViolation.emptyNote))
                + notIndexed.map { .notIndexed(NoteID(rawValue: $0)) }
                + indexedWithNoNote.map(InvariantViolation.indexedWithNoNote)
        }
    }
}

extension NoteRecord {
    /// The index's own record of its entries, one row for each note it holds, under the note's rowid. Reading the index
    /// itself would return the notes' own rowids, as an external-content table does.
    private static let searchIndexEntries = Table(searchIndex.tableName + "_docsize")

    /// The notes the search index holds no entry for.
    fileprivate static var notIndexed: QueryInterfaceRequest<NoteRecord> {
        filter(!searchIndexEntries.select(Column.rowID).contains(Column.rowID))
    }

    /// The rowids of the search index's entries that have no note.
    fileprivate static var searchIndexEntriesWithNoNote: QueryInterfaceRequest<Int64> {
        searchIndexEntries.select(Column.rowID, as: Int64.self).filter(!select(Column.rowID).contains(Column.rowID))
    }
}
