public import Foundation

/// A link, phone number, address or date found in a note's text, with the URL that opens it in the app that handles
/// it. The system's detector finds them, so what it finds follows the device's locale.
public struct DetectedItem: Sendable, Equatable {
    /// Where the item is in the text, rounded out to whole characters. It may run over a line break.
    public let range: Range<String.Index>
    /// The browser for a link, the call prompt for a phone number, Maps for an address, Calendar for a date.
    public let url: URL

    /// Every item in `text`, in order. A date is kept only when it names its day, as in `3 Dec` or `12/05`: the
    /// detector reads `tomorrow`, `Friday` or `at 3pm` against today, not the day the note was written. An item whose
    /// URL can't be built is left out, so nothing is underlined that a tap can't open.
    public static func items(in text: String) -> [DetectedItem] {
        detector().matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { result in
            let whole = (text as NSString).rangeOfComposedCharacterSequences(for: result.range)
            guard let range = Range(whole, in: text), result.resultType != .date || namesADay(text[range]) else {
                return nil
            }
            return url(for: result, at: range, in: text).map { DetectedItem(range: range, url: $0) }
        }
    }

    /// The URL that opens what `result` found at `range`, or none when it can't be built.
    private static func url(for result: NSTextCheckingResult, at range: Range<String.Index>, in text: String) -> URL? {
        switch result.resultType {
        case .link:
            return result.url
        case .phoneNumber:
            return result.phoneNumber.flatMap { URL(string: "tel:" + $0.filter { $0.isNumber || $0 == "+" }) }
        case .address:
            var maps = URLComponents()
            maps.scheme = "https"
            maps.host = "maps.apple.com"
            maps.path = "/"
            maps.queryItems = [URLQueryItem(name: "q", value: String(text[range]))]
            return maps.url
        case .date:
            return result.date.flatMap { URL(string: "calshow:\(Int($0.timeIntervalSinceReferenceDate))") }
        default:
            return nil
        }
    }

    /// Whether `date` has a day of the month in figures: a number from 1 to 31 that isn't part of a time, such as
    /// `10:30` or `3pm`, or a count, such as `2 weeks`.
    private static func namesADay(_ date: Substring) -> Bool {
        date.matches(of: #/\d+/#).contains { number in
            guard let day = Int(number.output), (1...31).contains(day) else {
                return false
            }
            let isAfterAColon = date[..<number.range.lowerBound].last == ":"
            let after = date[number.range.upperBound...].lowercased()
            return !isAfterAColon && !notADay.contains { after.hasPrefix($0) }
        }
    }

    /// What can follow a number to make it a time or a count rather than a day of the month. The words are English:
    /// in another language a count such as `2 semanas` still reads as a day.
    private static let notADay = [
        ":", "am", "pm", "h", " am", " pm", " day", " week", " month", " year", " hour", " min",
    ]

    /// The system's detector for links, phone numbers, addresses and dates. A new one for each call, because the
    /// detector isn't safe to share between threads.
    private static func detector() -> NSDataDetector {
        let types: NSTextCheckingResult.CheckingType = [.link, .phoneNumber, .address, .date]
        do {
            return try NSDataDetector(types: types.rawValue)
        } catch {
            fatalError("NSDataDetector rejects the checking types it documents: \(error)")
        }
    }
}
