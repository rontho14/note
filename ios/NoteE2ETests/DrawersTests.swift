import NoteUI
import XCTest

nonisolated final class DrawersTests: XCTestCase {
    @MainActor func testDrawersAreAddedAndRenamedInPlaceAndKeptAcrossALaunch() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        showDrawers(app)

        app.addDrawerButton.tap()
        XCTAssertTrue(app.drawerNameField.waitToExist(timeout: 5), "the new row holds a field")
        XCTAssertTrue(app.keyboards.firstMatch.waitToExist(timeout: 5), "the keyboard came up")
        XCTAssertFalse(app.addDrawerButton.exists, "one drawer is named at a time")
        app.drawerNameField.typeText("Work")
        attachScreenshot(of: app, named: AccessibilityID.drawersName)
        app.drawerNameField.typeText("\n")
        waitForDrawers(["Work"], in: app)

        app.addDrawerButton.tap()
        XCTAssertTrue(app.drawerNameField.waitToExist(timeout: 5))
        app.drawerNameField.typeText("Travel")
        app.swipeAlongTheStrip(.towardTheRightEnd)
        assertShown(AccessibilityID.notes, in: app)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.drawers, in: app)
        waitForDrawers(["Work", "Travel"], in: app)

        app.addDrawerButton.tap()
        XCTAssertTrue(app.drawerNameField.waitToExist(timeout: 5))
        app.drawerNameField.typeText("\n")
        XCTAssertTrue(app.drawerNameField.waitToGo(timeout: 5))
        waitForDrawers(["Work", "Travel"], in: app)

        choose(AccessibilityID.drawersRename, onDrawer: 0, in: app)
        XCTAssertTrue(app.drawerNameField.waitToExist(timeout: 5))
        XCTAssertTrue(app.keyboards.firstMatch.waitToExist(timeout: 5), "the keyboard came up")
        XCTAssertEqual(app.drawerNameField.value as? String, "Work", "the field holds the name")
        app.drawerNameField.clearAndType("Office\n")
        waitForDrawers(["Office", "Travel"], in: app)
        attachScreenshot(of: app, named: "\(AccessibilityID.drawers).named")

        app.relaunch()
        showDrawers(app)
        waitForDrawers(["Office", "Travel"], in: app)
    }

    @MainActor func testDeletingADrawerAsksFirst() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        showDrawers(app)
        app.addDrawerButton.tap()
        XCTAssertTrue(app.drawerNameField.waitToExist(timeout: 5))
        app.drawerNameField.typeText("Work\n")
        waitForDrawers(["Work"], in: app)

        choose(AccessibilityID.drawersDelete, onDrawer: 0, in: app)
        XCTAssertTrue(app.buttons[AccessibilityID.deletionCancel].waitToExist(timeout: 5), "it asks first")
        attachScreenshot(of: app, named: AccessibilityID.deletion)
        app.buttons[AccessibilityID.deletionCancel].tap()
        XCTAssertTrue(app.deletionSheet.waitToGo(timeout: 5))
        waitForDrawers(["Work"], in: app)

        choose(AccessibilityID.drawersDelete, onDrawer: 0, in: app)
        XCTAssertTrue(app.buttons[AccessibilityID.deletionConfirm].waitToExist(timeout: 5))
        app.buttons[AccessibilityID.deletionConfirm].tap()
        XCTAssertTrue(app.deletionSheet.waitToGo(timeout: 5))
        waitForDrawers([], in: app)
    }

    @MainActor private func choose(_ action: String, onDrawer index: Int, in app: XCUIApplication) {
        app.drawerRows.element(boundBy: index).press(forDuration: 1)
        let button = app.buttons[action]
        XCTAssertTrue(button.waitToExist(timeout: 5), "the held drawer shows its menu")
        button.tap()
    }

    @MainActor private func waitForDrawers(
        _ names: [String], in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        _ = waitFor(app.drawerRows, "the drawers \(names)", file: file, line: line) {
            $0.allElementsBoundByIndex.map(\.label) == names
        }
    }
}

extension XCUIApplication {
    @MainActor fileprivate var addDrawerButton: XCUIElement {
        buttons[AccessibilityID.drawersAdd]
    }

    @MainActor fileprivate var drawerNameField: XCUIElement {
        textFields[AccessibilityID.drawersName]
    }

    @MainActor fileprivate var deletionSheet: XCUIElement {
        descendants(matching: .any)[AccessibilityID.deletion]
    }

    @MainActor fileprivate var drawerRows: XCUIElementQuery {
        descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.drawersRowPrefix))
    }
}
