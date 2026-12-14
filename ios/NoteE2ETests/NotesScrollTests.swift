import NoteUI
import XCTest

nonisolated final class NotesScrollTests: XCTestCase {
    @MainActor func testScrollingTenThousandNotes() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(10_000)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        let list = app.descendants(matching: .any)[AccessibilityID.notes].collectionViews.firstMatch
        XCTAssertTrue(list.waitToExist(timeout: 15))
        attachScreenshot(of: app, named: "\(AccessibilityID.notes).seeded")

        let options = XCTMeasureOptions()
        options.iterationCount = 3
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options) {
            for _ in 0..<3 {
                list.swipeUp(velocity: .fast)
            }
        }
    }
}
