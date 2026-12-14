public import Foundation

public enum ListDate {
    public static func text(for date: Date, now: Date, calendar: Calendar) -> String {
        if now.timeIntervalSince(date) < 60 {
            return "now"
        }
        if calendar.isDate(date, inSameDayAs: now) {
            return "today"
        }
        return date.formatted(
            Date.VerbatimFormatStyle(
                format: "\(day: .defaultDigits) \(month: .abbreviated)", locale: Locale(identifier: "en_US_POSIX"),
                timeZone: calendar.timeZone, calendar: calendar))
    }
}
