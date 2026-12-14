public import Foundation

public enum Reopening {
    public static let window: Duration = .seconds(300)

    public static func cutoff(now: Date) -> Date {
        now.addingTimeInterval(-(window / .seconds(1)))
    }

    public static func keeps(leftAt: Date, now: Date) -> Bool {
        leftAt > cutoff(now: now)
    }
}
