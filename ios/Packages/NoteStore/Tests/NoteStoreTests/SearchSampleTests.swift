import Foundation
import NoteCore
import NoteCoreTesting
import NoteStore
import NoteStoreTesting
import Testing

/// Runs the written matching set through the real index. `SearchSamples/Notes` holds one `.txt` file per note, whose
/// first line is `# ` and its title, or `#` alone for none, and whose other lines are its text. Each line of
/// `SearchSamples/queries.txt` is a kind tag, the query, ` => `, and the names of the notes it must find, or `-` for
/// none. Each line of `SearchSamples/typos.txt` is an edit tag, a misspelling, ` => ` and the note it must find as a
/// close match, or `keep`, a word, ` => ` and `-` for a word that must not be corrected.
struct SearchSampleTests {
    static let minimumNotes = 30
    static let minimumQueries = 60
    static let kinds = ["prefix", "accent", "words", "punctuation", "lines", "title", "fold", "decomposed"]
    static let minimumMisspellings = 60
    static let minimumOfEachEdit = 10
    static let minimumKept = 20
    static let edits = ["missing", "extra", "wrong", "swapped", "accent"]

    @Test func theSetIsLargeEnoughAndHoldsEveryKindOfQuery() throws {
        let set = try MatchingSet.load()

        #expect(set.names.count >= Self.minimumNotes)
        #expect(set.queries.count >= Self.minimumQueries)
        for kind in Self.kinds {
            #expect(set.queries.contains { $0.kind == kind }, "no query of kind \(kind)")
        }
        #expect(set.queries.allSatisfy { Self.kinds.contains($0.kind) })
    }

    /// The matching set judges what matches as typed. A query it expects to find nothing may find close matches, such
    /// as `hauptstrasse` for `Hauptstraße`, which the typo set judges.
    @Test func everyQueryFindsExactlyItsNotesAsTyped() async throws {
        let set = try MatchingSet.load()
        let storage = try await set.stored()

        for query in set.queries {
            let asTyped = try await storage.notesFoundAsTyped(query.text).map(set.name(of:))

            #expect(Set(asTyped) == query.notes, "\(query.line)")
        }
    }

    /// The index decides what matches, and the result has to show where. Every letter of the set folds the same both
    /// ways, so no note it finds falls back to an untinted first line.
    @Test func everyNoteFoundShowsItsMatchTinted() async throws {
        let set = try MatchingSet.load()
        let storage = try await set.stored()

        for query in set.queries {
            guard case .found(let results) = try await storage.search(query.text) else {
                continue
            }
            for result in results.found {
                if case .firstLine = result.line.place {
                    Issue.record("\(query.line): \(set.name(of: result)) shows no match")
                }
            }
        }
    }

    @Test func theTypoSetIsLargeEnoughAndHoldsEveryKindOfEdit() throws {
        let typos = try MatchingSet.typos()
        let misspellings = typos.filter { $0.kind != "keep" }

        #expect(misspellings.count >= Self.minimumMisspellings)
        for edit in Self.edits {
            #expect(misspellings.count { $0.kind == edit } >= Self.minimumOfEachEdit, "too few of edit \(edit)")
        }
        #expect(typos.count { $0.kind == "keep" } >= Self.minimumKept)
        #expect(typos.allSatisfy { Self.edits.contains($0.kind) || $0.kind == "keep" })
    }

    @Test func everyMisspellingFindsItsNoteAsACloseMatch() async throws {
        let set = try MatchingSet.load()
        let storage = try await set.stored()

        for typo in try MatchingSet.typos() where typo.kind != "keep" {
            let results = try await storage.results(typo.text)

            #expect(results.match == .close, "\(typo.line)")
            #expect(typo.notes.isSubset(of: results.found.map(set.name(of:))), "\(typo.line)")
        }
    }

    @Test func noProtectedWordIsCorrected() async throws {
        let set = try MatchingSet.load()
        let storage = try await set.stored()

        for typo in try MatchingSet.typos() where typo.kind == "keep" {
            let outcome = try await storage.search(typo.text)
            if case .found(let results) = outcome {
                #expect(results.match == .asTyped, "\(typo.line)")
            } else {
                #expect(outcome == .noMatch, "\(typo.line)")
            }
        }
    }
}

private struct MatchingSet {
    struct Query {
        let line: String
        let kind: String
        let text: String
        let notes: Set<String>
    }

    let notes: [Note]
    let names: [NoteID: String]
    let queries: [Query]

    static func load() throws -> MatchingSet {
        let files = Bundle.module.urls(forResourcesWithExtension: "txt", subdirectory: "SearchSamples/Notes") ?? []
        var notes: [Note] = []
        var names: [NoteID: String] = [:]
        for (index, file) in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }).enumerated() {
            let note = try note(from: file, modifiedAt: .milliseconds(1_000 * Int64(index + 1)))
            notes.append(note)
            names[note.id] = file.deletingPathExtension().lastPathComponent
        }
        let queries = try #require(
            Bundle.module.url(forResource: "queries", withExtension: "txt", subdirectory: "SearchSamples"))
        return MatchingSet(
            notes: notes, names: names,
            queries: try String(contentsOf: queries, encoding: .utf8).split(separator: "\n").map {
                try query(String($0))
            })
    }

    /// The lines of the typo set.
    static func typos() throws -> [Query] {
        let typos = try #require(
            Bundle.module.url(forResource: "typos", withExtension: "txt", subdirectory: "SearchSamples"))
        return try String(contentsOf: typos, encoding: .utf8).split(separator: "\n").map { try query(String($0)) }
    }

    func name(of result: SearchResult) -> String {
        name(of: result.id)
    }

    func name(of id: NoteID) -> String {
        names[id] ?? "a note the set doesn't hold"
    }

    /// A store holding every note of the set.
    func stored() async throws -> SQLiteNoteStorage {
        let storage = try NoteDatabase.openInMemory()
        try await storage.save(contentsOf: notes)
        return storage
    }

    private static func note(from file: URL, modifiedAt: Date) throws -> Note {
        let content = try String(contentsOf: file, encoding: .utf8)
        let firstLine = try #require(
            content.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).first)
        let text = content.dropFirst(firstLine.count + 1)
        let title = firstLine.hasPrefix("# ") ? String(firstLine.dropFirst(2)) : nil
        #expect(title != nil || firstLine == "#", "\(file.lastPathComponent) starts with neither # nor # and a title")
        return Note.sample(String(text), modifiedAt: modifiedAt, title: title)
    }

    private static func query(_ line: String) throws -> Query {
        let kindEnd = try #require(line.firstIndex(of: " "), "\(line) has no kind tag")
        let arrow = try #require(line.range(of: " => "), "\(line) has no =>")
        let notes = line[arrow.upperBound...]
        return Query(
            line: line, kind: String(line[..<kindEnd]),
            text: String(line[line.index(after: kindEnd)..<arrow.lowerBound]),
            notes: notes == "-" ? [] : Set(notes.split(separator: " ").map(String.init)))
    }
}
