public import Foundation
import GRDB
public import NoteCore

public struct SQLiteNoteStorage: NoteStorage {
    private let writer: any DatabaseWriter
    private let copies: PreMigrationCopies

    init(writer: any DatabaseWriter, copies: PreMigrationCopies) {
        self.writer = writer
        self.copies = copies
    }

    public func save(contentsOf notes: [Note]) async throws {
        try Self.refuseEmpty(notes)
        try await write { db in
            for note in notes {
                try Self.store(note, in: db)
            }
        }
    }

    public func save(_ note: Note, in drawer: NoteDrawer) async throws {
        try Self.refuseEmpty([note])
        try await write { db in
            try Self.store(note, in: db)
            try Self.update(note.id, NoteRecord.Columns.drawerID, to: drawer.databaseValue, in: db)
        }
    }

    private static func refuseEmpty(_ notes: [Note]) throws {
        guard !notes.contains(where: \.isEmpty) else {
            throw NoteStorageError.emptyNote
        }
    }

    private static func store(_ note: Note, in db: Database) throws {
        try db.execute(
            literal: """
                INSERT INTO note (id, text, cursor, createdAt, modifiedAt, title, savedAt, trashedAt)
                VALUES (
                    \(note.id.rawValue), \(note.text), \(note.cursor), \(note.createdAt), \(note.modifiedAt),
                    \(note.title), \(note.saveState.databaseValue), \(note.trashState.databaseValue))
                ON CONFLICT (id) DO UPDATE
                SET text = excluded.text, cursor = excluded.cursor, modifiedAt = excluded.modifiedAt,
                    title = excluded.title, savedAt = excluded.savedAt, trashedAt = excluded.trashedAt
                """
        )
    }

    public func note(id: NoteID) async throws -> Note? {
        try await read { db in
            try NoteRecord.fetchOne(db, key: id.rawValue)?.note
        }
    }

    public func mostRecentUnsavedNote(modifiedAfter cutoff: Date) async throws -> Note? {
        try await read { db in
            try NoteRecord
                .filter(NoteRecord.Columns.modifiedAt > cutoff)
                .filter(NoteRecord.isOutsideTheTrash && NoteRecord.hasUnsavedEdits)
                .order(literal: NoteRecord.newestFirstOrder)
                .fetchOne(db)?
                .note
        }
    }

    public func search(_ typed: String) async throws -> SearchOutcome {
        try await read { db in
            let words = try db.makeTokenizer(NoteRecord.searchTokenizer).tokenize(query: typed)
                .filter { !$0.flags.contains(.colocated) }.map(\.token)
            guard !words.isEmpty else {
                return .noWords
            }
            let asTyped = try Self.outcome(of: words.map(SearchTerm.prefix), in: db)
            guard case .noMatch = asTyped else {
                return asTyped
            }
            return try Self.closeMatches(of: words, in: db)
        }
    }

    private static func closeMatches(of words: [String], in db: Database) throws -> SearchOutcome {
        let misspelled = try misspelledWords(of: words, in: db)
        guard !misspelled.isEmpty else {
            return .noMatch
        }
        var terms: [SearchTerm] = []
        for word in words {
            guard misspelled.contains(word) else {
                terms.append(.prefix(word))
                continue
            }
            guard case .correctable(let misspelledWord) = TypoTolerance.correction(for: word) else {
                return .noMatch
            }
            let candidates = try NoteRecord.searchWords(ofLengthIn: misspelledWord.closeLengths).fetchAll(db)
            guard case .found(let close) = misspelledWord.closeWords(among: candidates) else {
                return .noMatch
            }
            terms.append(.anyOf(close))
        }
        return try outcome(of: terms, in: db)
    }

    private static func misspelledWords(of words: [String], in db: Database) throws -> [String] {
        guard words.count > 1 else {
            return words
        }
        return try words.filter { try NoteRecord.outsideTheTrash(matching: [.prefix($0)]).isEmpty(db) }
    }

    private static func outcome(of terms: [SearchTerm], in db: Database) throws -> SearchOutcome {
        let read =
            try NoteRecord
            .outsideTheTrash(matching: terms)
            .order(literal: NoteRecord.newestFirstOrder)
            .limit(SearchResults.readLimit)
            .fetchAll(db)
            .map(\.filed)
        return SearchOutcome(read: read, terms: terms)
    }

    public func deletePermanently(id: NoteID) async throws {
        try await deletePermanently(NoteRecord.filter(key: id.rawValue))
    }

    public func moveToTrash(id: NoteID, now: Date) async throws {
        try await update(id, NoteRecord.Columns.trashedAt, to: now)
    }

    public func restoreFromTrash(id: NoteID) async throws {
        try await update(id, NoteRecord.Columns.trashedAt, to: Date?.none)
    }

    public func noteSummaries() -> any AsyncSequence<[NoteSummary], any Error> {
        following { db in try NoteSummaryRecord.newestFirst.fetchAll(db).map(\.summary) }
    }

    public func newestNotes(
        in limits: [NoteDrawer: Int]
    ) -> any AsyncSequence<[NoteDrawer: [NoteSummary]], any Error> {
        following { db in
            var notes: [NoteDrawer: [NoteSummary]] = [:]
            for (drawer, limit) in limits {
                notes[drawer] = try NoteSummaryRecord.newestFirst(in: drawer, limit: limit).fetchAll(db).map(\.summary)
            }
            return notes
        }
    }

    public func rename(id: NoteID, title: String?) async throws {
        try await update(id, NoteRecord.Columns.title, to: title)
    }

    public func drawer(of id: NoteID) async throws -> NoteDrawer? {
        try await read { db in
            try Row.fetchOne(db, NoteRecord.filter(key: id.rawValue).select(NoteRecord.Columns.drawerID)).map { row in
                let drawerID: UUID? = try row.decode(forColumn: NoteRecord.Columns.drawerID)
                return drawerID.map { .drawer(DrawerID(rawValue: $0)) } ?? .unsorted
            }
        }
    }

    public func move(id: NoteID, to drawer: NoteDrawer) async throws {
        try await update(id, NoteRecord.Columns.drawerID, to: drawer.databaseValue)
    }

    public func trashSummaries() -> any AsyncSequence<[TrashedNoteSummary], any Error> {
        following { db in try TrashedNoteSummaryRecord.mostRecentlyTrashedFirst.fetchAll(db).map(\.summary) }
    }

    public func purgeTrash(trashedBefore cutoff: Date) async throws {
        try await deletePermanently(NoteRecord.filter(NoteRecord.Columns.trashedAt < cutoff))
        try await emptyWriteAheadLog()
    }

    public func drawerLists() -> any AsyncSequence<DrawerList, any Error> {
        following { db in
            DrawerList(
                unsortedCount: try NoteRecord.filter(NoteRecord.isIn(.unsorted) && NoteRecord.isOutsideTheTrash)
                    .fetchCount(db),
                drawers: try DrawerSummaryRecord.inOrder.fetchAll(db).map(\.summary))
        }
    }

    public func nameDrawer(id: DrawerID, name: String) async throws {
        try await write { db in
            try db.execute(
                literal: """
                    INSERT INTO drawer (id, name, position)
                    SELECT \(id.rawValue), \(name), ifnull(max(position), 0) + 1 FROM drawer WHERE true
                    ON CONFLICT (id) DO UPDATE SET name = excluded.name
                    """)
        }
    }

    public func orderDrawers(_ ids: [DrawerID]) async throws {
        try await write { db in
            for (index, id) in ids.enumerated() {
                try db.execute(literal: "UPDATE drawer SET position = \(index + 1) WHERE id = \(id.rawValue)")
            }
        }
    }

    public func deleteDrawer(id: DrawerID) async throws {
        try await write { db in
            try db.execute(literal: "DELETE FROM drawer WHERE id = \(id.rawValue)")
        }
    }

    private func update(
        _ id: NoteID, _ column: Column, to value: (some DatabaseValueConvertible & Sendable)?
    ) async throws {
        try await write { db in try Self.update(id, column, to: value, in: db) }
    }

    private static func update(
        _ id: NoteID, _ column: Column, to value: (some DatabaseValueConvertible)?, in db: Database
    ) throws {
        _ = try NoteRecord.filter(key: id.rawValue).updateAll(db, column.set(to: value))
    }

    private func deletePermanently(_ doomed: QueryInterfaceRequest<NoteRecord>) async throws {
        try await write { db in
            guard let oldest = try doomed.select(min(NoteRecord.Columns.createdAt), as: Date.self).fetchOne(db) else {
                return
            }
            try copies.removeAny(madeAfter: oldest)
            try doomed.deleteAll(db)
            try db.execute(literal: NoteRecord.mergeSearchIndex)
        }
    }

    private func emptyWriteAheadLog() async throws {
        try await NoteDatabase.reportingFailuresAsync {
            _ = try await writer.barrierWriteWithoutTransaction { try $0.checkpoint(.truncate) }
        }
    }

    private func read<Value: Sendable>(_ value: @escaping @Sendable (Database) throws -> Value) async throws -> Value {
        try await NoteDatabase.reportingFailuresAsync { try await writer.read(value) }
    }

    private func write(_ change: @escaping @Sendable (Database) throws -> Void) async throws {
        try await NoteDatabase.reportingFailuresAsync { try await writer.write(change) }
    }

    private func following<Value: Sendable>(
        _ value: @escaping @Sendable (Database) throws -> Value
    ) -> any AsyncSequence<Value, any Error> {
        ValueObservation
            .tracking { db in try NoteDatabase.reportingFailures { try value(db) } }
            .values(in: writer)
    }
}
