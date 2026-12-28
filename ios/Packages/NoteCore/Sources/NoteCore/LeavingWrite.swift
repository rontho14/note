public import Foundation

public enum LeavingWrite: Sendable {
    case askFirst
    case apply(TextChange)

    public init(_ screen: TextOnScreen, over stored: StoredNote, answer: SaveSheetOutcome, now: Date) {
        switch (answer, screen, stored) {
        case (.answered(.save(let fields)), _, .stored(let stored)):
            let current = stored.edited(to: screen, now: now)
            self = .apply(.file(current.saved(title: fields.title, now: now), in: fields.drawer))
        case (.answered(.delete), _, .stored(let stored)):
            self = .apply(.trash(stored.edited(to: screen, now: now).trashed(now: now)))
        case (_, .erased(let lastText), _):
            self = .apply(TextChange(erasing: lastText, over: stored, now: now))
        case (_, .typed, .stored(let stored)) where !stored.isDraft:
            let current = stored.edited(to: screen, now: now)
            let isSaved = current.hasSameText(as: stored) && !stored.hasUnsavedEdits
            self = .apply(isSaved ? .nothing : .save(current.saved(now: now)))
        case (_, .typed, _):
            self = .askFirst
        }
    }

    public static func asksFirst(_ screen: TextOnScreen, over stored: StoredNote) -> Bool {
        switch (screen, stored) {
        case (.erased, _):
            false
        case (.typed, .notYet):
            true
        case (.typed, .stored(let stored)):
            stored.isDraft
        }
    }
}
