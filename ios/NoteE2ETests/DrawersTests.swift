import NoteUI
import XCTest

nonisolated final class DrawersTests: XCTestCase {
    @MainActor var report: [String] = []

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

    @MainActor func testADrawerDraggedPastTheOthersKeepsItsPlaceAcrossALaunchAndInTheSaveSheet() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        showDrawers(app)
        for name in ["Work", "Travel", "Books"] {
            app.addDrawerButton.tap()
            XCTAssertTrue(app.drawerNameField.waitToExist(timeout: 5))
            app.drawerNameField.typeText("\(name)\n")
            XCTAssertTrue(app.drawerNameField.waitToGo(timeout: 5))
        }
        waitForDrawers(["Work", "Travel", "Books"], in: app)

        app.drag(app.drawerRows.element(boundBy: 0), onto: app.drawerRows.element(boundBy: 2))
        waitForDrawers(["Travel", "Books", "Work"], in: app)
        app.unsortedRow.tap()
        XCTAssertTrue(waitUntil(timeout: 5) { app.unsortedRow.value as? String == "0, open" })
        app.drag(app.drawerRows.element(boundBy: 2), onto: app.unsortedRow)
        waitForDrawers(["Work", "Travel", "Books"], in: app)
        XCTAssertEqual(app.unsortedRow.value as? String, "0", "a drag closes the open drawers")
        app.drag(app.unsortedRow, onto: app.drawerRows.element(boundBy: 2))
        waitForDrawers(["Work", "Travel", "Books"], in: app)
        XCTAssertLessThan(app.unsortedRow.frame.minY, app.drawerRows.firstMatch.frame.minY, "Unsorted stays first")
        app.drag(app.drawerRows.element(boundBy: 1), onto: app.drawerRows.element(boundBy: 0))
        waitForDrawers(["Travel", "Work", "Books"], in: app)
        attachScreenshot(of: app, named: "\(AccessibilityID.drawers).reordered")

        app.relaunch()
        app.textViews[AccessibilityID.writeText].typeText("Plan")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        XCTAssertTrue(app.saveSheet.waitToExist(timeout: 5))
        let chips = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.saveDrawerPrefix))
        XCTAssertEqual(chips.allElementsBoundByIndex.map(\.label), ["Travel", "Work", "Books"])
    }

    @MainActor func testDiagA() { diagnose(hold: 0.4, onto: 2, from: 0) }
    @MainActor func testDiagB() { diagnose(hold: 0.6, onto: 2, from: 0) }
    @MainActor func testDiagC() { diagnose(hold: 0.8, onto: 2, from: 0) }
    @MainActor func testDiagD() { diagnose(hold: 1.0, onto: 2, from: 0) }
    @MainActor func testDiagE() { diagnose(hold: 0.6, onto: 0, from: 2) }
    @MainActor private func diagnose(hold: TimeInterval, onto target: Int, from source: Int) {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        showDrawers(app)
        for name in ["Work", "Travel", "Books"] {
            app.addDrawerButton.tap()
            _ = app.drawerNameField.waitToExist(timeout: 5)
            app.drawerNameField.typeText("\(name)\n")
            _ = app.drawerNameField.waitToGo(timeout: 5)
        }
        let rows = app.drawerRows
        for round in 1...2 {
            rows.element(boundBy: source).press(
                forDuration: hold, thenDragTo: rows.element(boundBy: target), withVelocity: .slow,
                thenHoldForDuration: 1)
            Thread.sleep(forTimeInterval: 2)
            let menu = app.buttons[AccessibilityID.drawersRename].exists
            print("DIAG hold=\(hold) \(source)->\(target) round=\(round) menu=\(menu)")
            report.append(
                "round \(round) menu \(menu) order \(rows.allElementsBoundByIndex.map(\.label)) trace \(app.addDrawerButton.value ?? "-")"
            )
            if menu { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap() }
        }
        XCTFail("DIAG \(hold) \(source)->\(target): " + report.joined(separator: " | "))
    }

    @MainActor func testALongDrawerOpensInPlaceClosesAndShowsItsLastNote() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(250)
        showDrawers(app)
        XCTAssertEqual(app.unsortedRow.value as? String, "250")

        app.unsortedRow.tap()
        _ = waitFor(app.notesInOpenDrawers, "the newest note first") { $0.firstMatch.label.contains("Seeded 0") }
        attachScreenshot(of: app, named: "\(AccessibilityID.drawers).long")
        app.unsortedRow.tap()
        XCTAssertTrue(app.notesInOpenDrawers.firstMatch.waitToGo(timeout: 5), "a second tap closes it")

        app.unsortedRow.tap()
        XCTAssertTrue(app.notesInOpenDrawers.firstMatch.waitToExist(timeout: 5))
        let last = app.notesInOpenDrawers.matching(NSPredicate(format: "label CONTAINS %@", "Seeded 249")).firstMatch
        for _ in 0..<40 where !last.exists {
            app.swipeUp(velocity: .fast)
        }
        XCTAssertTrue(last.exists, "every note can be reached")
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

    @MainActor fileprivate func drag(_ row: XCUIElement, onto target: XCUIElement) {
        row.press(forDuration: 1, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 1)
    }

    @MainActor fileprivate var deletionSheet: XCUIElement {
        descendants(matching: .any)[AccessibilityID.deletion]
    }

    @MainActor var drawerRows: XCUIElementQuery {
        descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.drawersRowPrefix))
    }
}
