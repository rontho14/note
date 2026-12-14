public import Foundation

public enum TrashExpiry {
    public static let day: TimeInterval = 24 * 60 * 60
    public static let keptForDays = 30
    private static let keptFor = Double(keptForDays) * day

    public static func cutoff(now: Date) -> Date {
        now - keptFor
    }

    public static func isExpired(trashedAt: Date, now: Date) -> Bool {
        trashedAt < cutoff(now: now)
    }

    public static func daysLeft(trashedAt: Date, now: Date) -> Int {
        let left = Int(((trashedAt + keptFor).timeIntervalSince(now) / day).rounded(.up))
        return min(max(left, 1), keptForDays)
    }
}
