import Foundation
import NoteCore
import NoteCoreTesting
import NoteStore
import NoteStoreTesting
import Testing

struct FuzzTests {
    @Test func aNoteStoredOverAnotherReadsBackByteForByte() async throws {
        let storage = try NoteDatabase.openInMemory()
        try await Fuzz.run(usualIterations: 300) { random in
            let first = random.note()
            let second = random.note(id: first.id)

            for note in [first, second] {
                try await storage.save(note)
                let stored = try #require(try await storage.note(id: note.id))
                try #require(stored.text.utf8.elementsEqual(note.text.utf8), "\(note.text.debugDescription)")
                try #require(stored.title.map { Array($0.utf8) } == note.title.map { Array($0.utf8) })
                try #require(stored.cursor == note.cursor)
                try #require(stored.createdAt == first.createdAt && stored.modifiedAt == note.modifiedAt)
                try #require(stored.saveState == note.saveState && stored.trashState == note.trashState)
            }
        }
    }

    @Test func theStartOfAnyWordInANoteFindsIt() async throws {
        let storage = try NoteDatabase.openInMemory()
        let id = NoteID(rawValue: UUID())
        try await Fuzz.run(usualIterations: 300) { random in
            let note = Note.sample(random.writtenText(), id: id)
            try await storage.save(note)
            let word = try #require(note.text.split(whereSeparator: \.isWhitespace).randomElement(using: &random))
            let typed = String(word.prefix(Int.random(in: 1...word.count, using: &random)))

            switch try await storage.search(typed) {
            case .noWords: break
            case .noMatch: throw NotFound(typed: typed, text: note.text)
            case .found(let results):
                try #require(results.match == .asTyped, "\(typed.debugDescription) in \(note.text.debugDescription)")
                try #require(results.found.map(\.id) == [note.id])
            }
        }
    }

    private struct NotFound: Error, CustomStringConvertible {
        let typed: String
        let text: String

        var description: String { "\(typed.debugDescription) doesn't find \(text.debugDescription)" }
    }
}
