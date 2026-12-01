public import Foundation

/// How recent a note must be for launch to reopen it, and how recently the app must have been left for a return to keep
/// it, instead of starting a blank one.
public enum Reopening {
    public static let window: Duration = .seconds(300)

    /// A note reopens when it was modified after this moment. The store takes it to find the recent note.
    public static func cutoff(now: Date) -> Date {
        now.addingTimeInterval(-(window / .seconds(1)))
    }

    /// Whether a return at `now` keeps the note on screen, for an app left at `leftAt`. The window runs from leaving,
    /// so a quick trip out, such as a tap on a phone number, comes back to the same note however old it is.
    public static func keeps(leftAt: Date, now: Date) -> Bool {
        leftAt > cutoff(now: now)
    }
}
