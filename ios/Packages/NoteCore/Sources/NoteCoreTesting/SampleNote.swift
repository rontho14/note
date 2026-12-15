public import Foundation
public import NoteCore

extension Note {
    public static func sample(
        _ text: String, id: NoteID = NoteID(rawValue: UUID()), cursor: Int = 0,
        createdAt: Date = Date(timeIntervalSince1970: 0.001), modifiedAt: Date = Date(timeIntervalSince1970: 0.001),
        title: String? = nil, saveState: SaveState = .draft, trashState: TrashState = .outside
    ) -> Note {
        Note(
            id: id, text: text, cursor: cursor, createdAt: createdAt, modifiedAt: modifiedAt, title: title,
            saveState: saveState, trashState: trashState)
    }
}
