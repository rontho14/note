import NoteUI
import XCTest

nonisolated final class ViewTests: XCTestCase {
    @MainActor func testAFlickShowsTheNoteShapedOnViewAndAFlickBackLeavesItOnWriteUnchanged() {
        let app = XCUIApplication()
        let text = app.textViews[AccessibilityID.writeText]
        app.launchWithNoNotes()
        let typed = "Ideas\nA paragraph under its heading, long enough to be read as one.\n\nGroceries:\nmilk\neggs"
        text.typeText(typed)

        app.swipeAlongTheStrip(.towardTheRightEnd)

        assertShown(AccessibilityID.view, in: app)
        let page = app.descendants(matching: .any)
        XCTAssertTrue(page[AccessibilityID.viewHeading].waitForExistence(timeout: 5))
        XCTAssertEqual(page[AccessibilityID.viewHeading].label, "Ideas")
        XCTAssertTrue(page[AccessibilityID.viewText].label.hasPrefix("A paragraph under its heading"))
        XCTAssertEqual(page[AccessibilityID.viewLabel].label, "Groceries:")
        XCTAssertEqual(
            page.matching(identifier: AccessibilityID.viewItem).allElementsBoundByIndex.map(\.label), ["milk", "eggs"])
        XCTAssertFalse(page[AccessibilityID.viewTitle].exists, "an untitled note shows nothing above its text")
        XCTAssertTrue(page[AccessibilityID.viewHeading].frame.minY < page[AccessibilityID.viewLabel].frame.minY)
        attachScreenshot(of: app, named: AccessibilityID.view)

        app.swipeAlongTheStrip(.towardTheLeftEnd)

        assertShown(AccessibilityID.write, in: app)
        app.waitForWriteScreen()
        XCTAssertEqual(text.value as? String, typed, "the note is still on write, unchanged")
    }

    @MainActor func testATitledNoteShowsItsTitleAboveItsText() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        app.textViews[AccessibilityID.writeText].typeText("Leave by four.")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        XCTAssertTrue(app.saveSheet.waitForExistence(timeout: 5))
        app.textFields[AccessibilityID.save.title].typeText("Trip\n")
        XCTAssertTrue(app.saveSheet.waitForNonExistence(timeout: 5))
        rows(in: app).firstMatch.tap()
        app.waitForWriteScreen()

        app.swipeAlongTheStrip(.towardTheRightEnd)

        let title = app.descendants(matching: .any)[AccessibilityID.viewTitle]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, "Trip")
    }

    @MainActor func testABlankNoteShowsBlankPaperThatVoiceOverCanReach() {
        let app = XCUIApplication()
        app.launchWithNoNotes()

        app.swipeAlongTheStrip(.towardTheRightEnd)

        assertShown(AccessibilityID.view, in: app)
        let blank = app.descendants(matching: .any)[AccessibilityID.viewBlank]
        XCTAssertTrue(blank.waitForExistence(timeout: 5))
        XCTAssertEqual(blank.label, "Blank note")
        attachScreenshot(of: app, named: AccessibilityID.viewBlank)
    }

    @MainActor func testADraftLeftOnViewStillAsksToBeSavedOnItsWayToNotes() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        app.textViews[AccessibilityID.writeText].typeText("Never saved")

        app.swipeAlongTheStrip(.towardTheRightEnd)
        assertShown(AccessibilityID.view, in: app)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.write, in: app)
        app.swipeAlongTheStrip(.towardTheLeftEnd)

        XCTAssertTrue(app.saveSheet.waitForExistence(timeout: 5), "leaving write for notes still asks first")
    }
}
