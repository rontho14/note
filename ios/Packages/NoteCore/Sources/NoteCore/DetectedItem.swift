public import Foundation

public struct DetectedItem: Sendable, Equatable {
    public let range: Range<String.Index>
    public let url: URL

    public static func items(in text: String) -> [DetectedItem] {
        detector().matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { result in
            let whole = (text as NSString).rangeOfComposedCharacterSequences(for: result.range)
            guard let range = Range(whole, in: text), result.resultType != .date || namesADay(text[range]) else {
                return nil
            }
            return url(for: result, at: range, in: text).map { DetectedItem(range: range, url: $0) }
        }
    }

    private static func url(for result: NSTextCheckingResult, at range: Range<String.Index>, in text: String) -> URL? {
        switch result.resultType {
        case .link:
            return result.url.flatMap { opensAPageMailOrCall($0) ? $0 : nil }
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

    private static func opensAPageMailOrCall(_ url: URL) -> Bool {
        switch url.scheme?.lowercased() {
        case "http", "https", "mailto", "tel": true
        default: false
        }
    }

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

    private static let notADay = [
        ":", "am", "pm", "h", " am", " pm", " day", " week", " month", " year", " hour", " min",
    ]

    private static func detector() -> NSDataDetector {
        let types: NSTextCheckingResult.CheckingType = [.link, .phoneNumber, .address, .date]
        do {
            return try NSDataDetector(types: types.rawValue)
        } catch {
            fatalError("NSDataDetector rejects the checking types it documents: \(error)")
        }
    }
}
