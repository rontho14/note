public import Foundation
import GRDB
public import NoteCore

public struct SQLiteNoteStorage: NoteStorage {
    private let writer: any DatabaseWriter

    init(writer: any DatabaseWriter) {
        self.writer = writer
    }

    public func save(contentsOf notes: [Note]) async throws {
        guard !notes.contains(where: \.isEmpty) else {
            throw NoteStorageError.emptyNote
        }
        try await writer.write { db in
            for note in notes {
                try db.execute(
                    literal: """
                        INSERT INTO note (id, text, cursor, createdAt, modifiedAt, title, savedAt, trashedAt)
                        VALUES (
                            \(note.id.rawValue), \(note.text), \(note.cursor), \(note.createdAt), \(note.modifiedAt),
                            \(note.title), \(note.savedAt), \(note.trashedAt))
                        ON CONFLICT (id) DO UPDATE
                        SET text = excluded.text, cursor = excluded.cursor, modifiedAt = excluded.modifiedAt,
                            title = excluded.title, savedAt = excluded.savedAt, trashedAt = excluded.trashedAt
                        """
                )
            }
        }
    }

    public func note(id: NoteID) async throws -> Note? {
        try await writer.read { db in
            try NoteRecord.fetchOne(db, key: id.rawValue)?.note
        }
    }

    public func mostRecentUnsavedNote(modifiedAfter cutoff: Date) async throws -> Note? {
        try await writer.read { db in
            try NoteRecord
                .filter(NoteRecord.Columns.modifiedAt > cutoff)
                .filter(NoteRecord.isOutsideTheTrash && NoteRecord.hasUnsavedEdits)
                .order(literal: NoteRecord.newestFirstOrder)
                .fetchOne(db)?
                .note
        }
    }

    public func search(_ typed: String) async throws -> SearchOutcome {
        try await writer.read { db in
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

    /// The close matches of `words`, which found no note together as typed. A query of one word has that word
    /// misspelled, since it just found nothing alone. Beside other words, a word is misspelled when it matches no note
    /// outside the trash alone. Each misspelled word becomes the close words `TypoTolerance` finds for it in the index's
    /// word list, and every other word stays as typed. No match when no word is misspelled, or when a misspelled word
    /// has no close word.
    private static func closeMatches(of words: [String], in db: Database) throws -> SearchOutcome {
        let misspelled =
            try words.count == 1
            ? words : words.filter { try NoteRecord.outsideTheTrash(matching: [.prefix($0)]).isEmpty(db) }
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

    /// What reading the notes outside the trash that hold a word for each of `terms` gives, newest first and at most
    /// `SearchResults.readLimit`.
    private static func outcome(of terms: [SearchTerm], in db: Database) throws -> SearchOutcome {
        let read =
            try NoteRecord
            .outsideTheTrash(matching: terms)
            .order(literal: NoteRecord.newestFirstOrder)
            .limit(SearchResults.readLimit)
            .fetchAll(db)
            .map(\.note)
        return SearchOutcome(read: read, terms: terms)
    }

    public func deletePermanently(id: NoteID) async throws {
        try await writer.write { db in
            _ = try NoteRecord.deleteOne(db, key: id.rawValue)
        }
    }

    public func moveToTrash(id: NoteID, now: Date) async throws {
        try await update(id, NoteRecord.Columns.trashedAt, to: now)
    }

    public func restoreFromTrash(id: NoteID) async throws {
        try await update(id, NoteRecord.Columns.trashedAt, to: Date?.none)
    }

    public func noteSummaries() -> any AsyncSequence<[NoteSummary], any Error> {
        ValueObservation
            .tracking { db in try NoteSummaryRecord.newestFirst.fetchAll(db).map(\.summary) }
            .values(in: writer)
    }

    public func rename(id: NoteID, title: String?) async throws {
        try await update(id, NoteRecord.Columns.title, to: title)
    }

    public func trashSummaries() -> any AsyncSequence<[TrashedNoteSummary], any Error> {
        ValueObservation
            .tracking { db in try TrashedNoteSummaryRecord.mostRecentlyTrashedFirst.fetchAll(db).map(\.summary) }
            .values(in: writer)
    }

    public func purgeTrash(trashedBefore cutoff: Date) async throws {
        try await writer.write { db in
            _ = try NoteRecord.filter(NoteRecord.Columns.trashedAt < cutoff).deleteAll(db)
        }
    }

    public func savedNoteCounts() -> any AsyncSequence<Int, any Error> {
        ValueObservation
            .tracking { db in
                try NoteRecord.filter(!NoteRecord.isDraft && NoteRecord.isOutsideTheTrash).fetchCount(db)
            }
            .values(in: writer)
    }

    /// A change made from the list: one `UPDATE` of the note `id`'s `column` to `value`, which writes no text, so it can't lose
    /// a store of the whole note or be lost to one.
    private func update(
        _ id: NoteID, _ column: Column, to value: (some DatabaseValueConvertible & Sendable)?
    ) async throws {
        try await writer.write { db in
            _ = try NoteRecord.filter(key: id.rawValue).updateAll(db, column.set(to: value))
        }
    }
}
