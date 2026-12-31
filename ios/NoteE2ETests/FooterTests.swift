import NoteUI
import XCTest

nonisolated final class FooterTests: XCTestCase {
    @MainActor func testEachIconGoesToItsScreenAndTheHighlightFollowsTapsAndSwipes() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        XCTAssertFalse(app.footerIcon(AccessibilityID.footerNotes).isHittable, "write has no footer")

        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.notes, in: app)
        assertHighlighted(AccessibilityID.footerNotes, in: app)
        assertShown(AccessibilityID.footer, in: app)
        for icon in [AccessibilityID.footerDrawers, AccessibilityID.footerNotes, AccessibilityID.footerWrite] {
            assertTouchTarget(app.footerIcon(icon))
        }
        XCTAssertTrue(app.keyboards.firstMatch.waitToGo(timeout: 5))
        attachScreenshot(of: app, named: AccessibilityID.footerNotes)

        app.footerIcon(AccessibilityID.footerDrawers).tap()
        assertShown(AccessibilityID.drawers, in: app)
        assertHighlighted(AccessibilityID.footerDrawers, in: app)
        assertShown(AccessibilityID.footer, in: app)
        XCTAssertLessThan(
            app.trashButton.frame.maxY, app.footerIcon(AccessibilityID.footerDrawers).frame.minY,
            "the trash sits above the footer")
        attachScreenshot(of: app, named: AccessibilityID.footerDrawers)

        app.swipeAlongTheStrip(.towardTheRightEnd)
        assertShown(AccessibilityID.notes, in: app)
        assertHighlighted(AccessibilityID.footerNotes, in: app)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.drawers, in: app)
        app.footerIcon(AccessibilityID.footerNotes).tap()
        assertShown(AccessibilityID.notes, in: app)

        app.footerIcon(AccessibilityID.footerWrite).tap()
        assertShown(AccessibilityID.write, in: app)
        app.waitForWriteScreen()
        XCTAssertFalse(app.footerIcon(AccessibilityID.footerNotes).isHittable, "write has no footer")
    }

    @MainActor func testTheKeyboardCoversTheFooter() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.notes, in: app)
        XCTAssertTrue(app.keyboards.firstMatch.waitToGo(timeout: 5))
        let resting = app.footerIcon(AccessibilityID.footerNotes).frame

        app.searchFields[AccessibilityID.notesSearch].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitToExist(timeout: 5))

        XCTAssertEqual(app.footerIcon(AccessibilityID.footerNotes).frame, resting)
    }

    @MainActor func testANoteStartedInsideADrawerIsFiledThereAndOneStartedFromNotesIsNot() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        showDrawers(app)
        app.buttons[AccessibilityID.drawersAdd].tap()
        let name = app.textFields[AccessibilityID.drawersName]
        XCTAssertTrue(name.waitToExist(timeout: 5))
        name.typeText("Work\n")
        XCTAssertTrue(name.waitToGo(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.waitToGo(timeout: 5))
        app.drawerRows.firstMatch.tap()
        XCTAssertTrue(app.staticTexts[AccessibilityID.drawersEmpty].waitToExist(timeout: 5), "Work is open")

        app.footerIcon(AccessibilityID.footerWrite).tap()
        assertShown(AccessibilityID.write, in: app)
        app.waitForWriteScreen()
        app.textViews[AccessibilityID.writeText].typeText("Plan")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        app.saveThroughTheSheet()
        _ = waitForRows(1, in: app, firstContaining: "WORK")

        app.footerIcon(AccessibilityID.footerWrite).tap()
        assertShown(AccessibilityID.write, in: app)
        app.waitForWriteScreen()
        app.textViews[AccessibilityID.writeText].typeText("Other")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        app.saveThroughTheSheet()
        _ = waitForRows(2, in: app, firstContaining: "UNSORTED")
    }

    @MainActor private func assertHighlighted(
        _ icon: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertTrue(
            waitUntil(timeout: 5) { app.footerIcon(icon).isSelected }, "\(icon) is highlighted", file: file, line: line)
    }
}

extension XCUIApplication {
    @MainActor fileprivate func footerIcon(_ identifier: String) -> XCUIElement {
        buttons[identifier]
    }
}
