public import Foundation
public import NoteCore

public struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixed = state
        mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixed ^ (mixed >> 31)
    }

    public mutating func text() -> String {
        (0..<Int.random(in: 0...30, using: &self)).map { _ in
            Self.pieces.randomElement(using: &self) ?? ""
        }.joined()
    }

    public mutating func writtenText() -> String {
        text() + "written"
    }

    public mutating func index(in text: String) -> String.Index {
        text.index(text.startIndex, offsetBy: Int.random(in: 0...text.count, using: &self))
    }

    public mutating func date() -> Date {
        Date(timeIntervalSince1970: Double(Int64.random(in: 0...32_000_000_000, using: &self)) / 8)
    }

    public mutating func note(id: NoteID = NoteID(rawValue: UUID())) -> Note {
        let text = writtenText()
        return Note(
            id: id, text: text, cursor: Int.random(in: 0...text.utf8.count, using: &self),
            createdAt: date(), modifiedAt: date(), title: Note.title(typed: self.text()),
            saveState: Bool.random(using: &self) ? .draft : .saved(at: date()),
            trashState: Bool.random(using: &self) ? .outside : .trashed(at: date()))
    }

    private static let pieces = [
        "a", "word ", "Groceries", ":", ".", "  ", "\t", "\n", "\r\n", "\r", "\u{2028}", "\u{85}", "👩🏽‍💻", "e\u{301}",
        "\u{301}", "A sentence that runs long enough to be far past any short line. ", "\u{0}", "\"", "*", "'", "%",
        "Straße", "İstanbul ", "ﬁnal ", "5 µg", "ΟΔΟΣ ", "नमस्ते ", "\u{1112}\u{1161}\u{11AB}", "한글", "日本語", "שלום ",
        "\u{200D}", "\u{FE0F}", "\u{1F1E7}", "½", "٣", "ǅ", "\u{F8FF}", "https://example.com ", "3 Dec ",
        "+1 415 555 0132 ",
    ]
}
