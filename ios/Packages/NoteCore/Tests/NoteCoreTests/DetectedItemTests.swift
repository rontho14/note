import Foundation
import NoteCore
import Testing

struct DetectedItemTests {
    @Test func aLinkAPhoneNumberAnAddressAndADateEachOpenTheirApp() {
        let text =
            "see https://example.com, call +351 21 342 7788, at Rua Augusta 120, 1100-053 Lisboa, on 3 December 2026"
        let items = DetectedItem.items(in: text)

        #expect(
            items.map { String(text[$0.range]) } == [
                "https://example.com", "+351 21 342 7788", "Rua Augusta 120, 1100-053 Lisboa", "3 December 2026",
            ])
        #expect(
            items.dropLast().map(\.url.absoluteString) == [
                "https://example.com",
                "tel:+351213427788",
                "https://maps.apple.com/?q=Rua%20Augusta%20120,%201100-053%20Lisboa",
            ])
        let calendar = items.last.map(\.url.absoluteString) ?? ""
        let seconds = TimeInterval(calendar.trimmingPrefix("calshow:")) ?? 0
        let day = Calendar.current.dateComponents(
            [.year, .month, .day], from: Date(timeIntervalSinceReferenceDate: seconds))
        #expect(calendar.hasPrefix("calshow:"))
        #expect([day.year, day.month, day.day] == [2026, 12, 3], "Calendar opens on the day the date names")
    }

    @Test(arguments: ["call tomorrow", "lunch Friday", "at 3pm", "at 10:30", "in 2 weeks", "next month"])
    func aDateThatDoesNotNameItsDayIsLeftPlain(text: String) {
        #expect(DetectedItem.items(in: text).isEmpty)
    }

    @Test(arguments: ["3 Dec", "December 3rd", "12/05/2026", "Dec 3 at 10:30"])
    func aDateThatNamesItsDayIsFound(text: String) {
        #expect(DetectedItem.items(in: text).map { String(text[$0.range]) }.first?.contains(where: \.isNumber) == true)
    }

    @Test(arguments: [
        "sms:+351213427788", "facetime://+351213427788", "shortcuts://run-shortcut?name=Send",
        "x-apple.systempreferences:root", "file:///etc/hosts", "ftp://example.com/a",
    ])
    func anAddressThatWouldOpenAnotherAppIsNotALink(address: String) {
        let schemes = DetectedItem.items(in: "see \(address) now").compactMap(\.url.scheme)

        #expect(Set(schemes).isSubset(of: ["http", "https", "mailto", "tel"]))
    }

    @Test(arguments: [
        ("HTTPS://Example.com/Page", "https"), ("http://example.com", "http"), ("example.com", "http"),
        ("ana@example.com", "mailto"), ("tel:+351213427788", "tel"),
    ])
    func aWebMailOrPhoneAddressIsALink(address: String, scheme: String) {
        #expect(DetectedItem.items(in: "see \(address) now").map { $0.url.scheme?.lowercased() } == [scheme])
    }

    @Test func anAddressOverTwoLinesIsOneItem() {
        let text = "Office:\n1 Infinite Loop\nCupertino, CA 95014"

        #expect(DetectedItem.items(in: text).map { String(text[$0.range]) } == ["1 Infinite Loop\nCupertino, CA 95014"])
    }
}
