public import Foundation

extension Date {
    public static func milliseconds(_ count: Int64) -> Date {
        Date(timeIntervalSince1970: Double(count) / 1_000)
    }

    public static func minutes(_ count: Double) -> Date {
        Date(timeIntervalSince1970: count * 60)
    }
}
