import NoteUI
import XCTest

nonisolated final class StorageFailureTests: XCTestCase {
    @MainActor func testASaveThatFailsSaysSoKeepsTheTextAndTryingAgainStoresIt() {
        let app = XCUIApplication()
        let text = app.textViews[AccessibilityID.writeText]
        let notice = app.staticTexts[AccessibilityID.noticeText]
        app.launchWithNoNotesFailingSaves(1)

        text.typeText("Kept")
        XCTAssertTrue(notice.waitToExist(timeout: 10), "the failed save shows")
        XCTAssertEqual(notice.label, "Not saved. This iPhone is full.")
        XCTAssertEqual(text.value as? String, "Kept")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "typing can go on")
        attachScreenshot(of: app, named: "\(AccessibilityID.write).notsaved")

        assertTouchTarget(app.buttons[AccessibilityID.noticeAction])
        app.buttons[AccessibilityID.noticeAction].tap()
        XCTAssertTrue(notice.waitToGo(timeout: 5), "the save that worked takes the notice away")

        app.relaunch()
        XCTAssertEqual(text.value as? String, "Kept")
    }

    @MainActor func testASwipeFromTextThatCannotBeStoredStaysOnWrite() {
        let app = XCUIApplication()
        app.launchWithNoNotesFailingSaves(100)
        app.textViews[AccessibilityID.writeText].typeText("Kept")

        app.swipeAlongTheStrip(.towardTheLeftEnd)

        XCTAssertTrue(app.staticTexts[AccessibilityID.noticeText].waitToExist(timeout: 5))
        XCTAssertFalse(app.saveSheet.exists)
        assertShown(AccessibilityID.write, in: app)
        XCTAssertEqual(app.textViews[AccessibilityID.writeText].value as? String, "Kept")
    }

    @MainActor func testADatabaseThatWillNotOpenOffersToTryAgainAndToTakeTheFileOut() {
        let app = XCUIApplication()
        app.launchWithADamagedDatabase()

        XCTAssertTrue(app.staticTexts[AccessibilityID.unopenedText].waitToExist(timeout: 10))
        attachScreenshot(of: app, named: AccessibilityID.unopened)
        app.buttons[AccessibilityID.unopenedRetry].tap()
        XCTAssertTrue(app.staticTexts[AccessibilityID.unopenedText].waitToExist(timeout: 5))
        XCTAssertTrue(app.buttons[AccessibilityID.unopenedShare].exists)

        app.launchWithNoNotes()
    }
}
