import NoteUI
import XCTest

nonisolated final class FilingTests: XCTestCase {
    @MainActor func testANoteIsFiledInADrawerAddedFromTheSaveSheetThenMovedAndRestoredToItsDrawer() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        app.textViews[AccessibilityID.writeText].typeText("Plan")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        XCTAssertTrue(app.saveSheet.waitToExist(timeout: 5))
        XCTAssertTrue(app.buttons[AccessibilityID.saveUnsorted].isSelected, "a new note starts in Unsorted")

        app.startAddingADrawerInTheSheet()
        app.drawerNameInTheSheet.typeText("Work")
        XCTAssertFalse(app.buttons[AccessibilityID.saveAdd].exists, "one drawer is named at a time")
        attachScreenshot(of: app, named: AccessibilityID.saveName)
        app.drawerNameInTheSheet.typeText("\n")
        XCTAssertTrue(app.chip("Work").waitToExist(timeout: 5))
        XCTAssertTrue(
            waitUntil(timeout: 5) { app.chip("Work").isSelected }, "the drawer just added is the one chosen")
        app.startAddingADrawerInTheSheet()
        app.drawerNameInTheSheet.typeText("Travel")
        app.chip("Work").tap()
        XCTAssertTrue(app.chip("Travel").waitToExist(timeout: 5), "tapping a chip ends the name being typed")
        XCTAssertTrue(app.chip("Work").isSelected && !app.chip("Travel").isSelected)
        attachScreenshot(of: app, named: "\(AccessibilityID.save.sheet).drawers")
        app.saveThroughTheSheet()
        _ = waitForRows(1, in: app, firstContaining: "WORK")

        moveTheNote(from: "Work", to: "Travel", in: app)
        _ = waitForRows(1, in: app, firstContaining: "TRAVEL")
        attachScreenshot(of: app, named: "\(AccessibilityID.notes).filed")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.drawers, in: app)
        let drawers = waitFor(app.drawerRows, "two drawers") { $0.count == 2 }
        XCTAssertEqual(drawers, ["Work", "Travel"], "drawers added from the sheet are on the drawers screen")
        XCTAssertEqual(app.drawerRows.element(boundBy: 1).value as? String, "1")

        app.swipeAlongTheStrip(.towardTheRightEnd)
        assertShown(AccessibilityID.notes, in: app)
        deleteRow(0, in: app)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.drawers, in: app)
        app.trashButton.tap()
        restoreFirstRowAndCloseTheSheet(app)
        XCTAssertTrue(app.staticTexts["Back in Travel"].waitToExist(timeout: 5))
    }

    @MainActor func testSaveWhileADrawerIsStillBeingNamedFilesTheNoteThere() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        app.textViews[AccessibilityID.writeText].typeText("Plan")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        XCTAssertTrue(app.saveSheet.waitToExist(timeout: 5))

        app.startAddingADrawerInTheSheet()
        app.drawerNameInTheSheet.typeText("Work")
        app.saveThroughTheSheet()

        _ = waitForRows(1, in: app, firstContaining: "WORK")
    }

    @MainActor func testADraftMovedToADrawerIsOfferedItOnItsFirstSave() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(1)
        app.textViews[AccessibilityID.writeText].typeText("Other")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        app.startAddingADrawerInTheSheet()
        app.drawerNameInTheSheet.typeText("Work\n")
        XCTAssertTrue(app.chip("Work").waitToExist(timeout: 5))
        app.saveThroughTheSheet()
        _ = waitForRows(2, in: app)

        chooseInTheMoveSheet("Work", forRow: 1, in: app)
        XCTAssertTrue(waitForRows(2, in: app)[1].contains("DRAFT"))
        rows(in: app).element(boundBy: 1).tap()
        app.waitForWriteScreen()
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        XCTAssertTrue(app.saveSheet.waitToExist(timeout: 5))

        XCTAssertTrue(app.chip("Work").isSelected)
    }

    @MainActor func testANoteIsFoundOpenedMovedAndDeletedInItsOpenDrawer() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        app.textViews[AccessibilityID.writeText].typeText("Plan")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        XCTAssertTrue(app.saveSheet.waitToExist(timeout: 5))
        app.startAddingADrawerInTheSheet()
        app.drawerNameInTheSheet.typeText("Work\n")
        XCTAssertTrue(app.chip("Work").waitToExist(timeout: 5))
        app.saveThroughTheSheet()
        _ = waitForRows(1, in: app, firstContaining: "WORK")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.drawers, in: app)

        app.drawerRows.firstMatch.tap()
        _ = waitFor(app.notesInOpenDrawers, "the note in Work") {
            $0.count == 1 && $0.firstMatch.label.contains("Plan")
        }
        attachScreenshot(of: app, named: "\(AccessibilityID.drawers).open")
        app.notesInOpenDrawers.firstMatch.tap()
        assertShown(AccessibilityID.view, in: app)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        app.waitForWriteScreen()
        showDrawers(app)

        app.notesInOpenDrawers.firstMatch.press(forDuration: 1)
        chooseMove(to: "Unsorted", in: app)
        XCTAssertTrue(
            app.staticTexts[AccessibilityID.drawersEmpty].waitToExist(timeout: 5), "Work is open and holds nothing")
        app.unsortedRow.tap()
        _ = waitFor(app.notesInOpenDrawers, "the note in Unsorted") { $0.count == 1 }

        app.notesInOpenDrawers.firstMatch.press(forDuration: 1)
        let delete = app.buttons[AccessibilityID.notesDelete]
        XCTAssertTrue(delete.waitToExist(timeout: 5), "the held note shows its menu")
        delete.tap()
        _ = waitFor(app.notesInOpenDrawers, "no notes") { $0.count == 0 }
        XCTAssertEqual(app.trashButton.value as? String, "1")
    }

    @MainActor private func moveTheNote(from current: String, to drawer: String, in app: XCUIApplication) {
        openTheMoveSheet(forRow: 0, in: app)
        XCTAssertTrue(app.moveRow(current).isSelected, "the note's drawer is checked")
        XCTAssertFalse(app.moveRow(drawer).isSelected)
        attachScreenshot(of: app, named: AccessibilityID.move)
        app.moveRow(drawer).tap()
        XCTAssertTrue(app.moveSheet.waitToGo(timeout: 5))
    }

    @MainActor private func chooseInTheMoveSheet(_ drawer: String, forRow row: Int, in app: XCUIApplication) {
        rows(in: app).element(boundBy: row).press(forDuration: 1)
        chooseMove(to: drawer, in: app)
    }

    @MainActor private func chooseMove(to drawer: String, in app: XCUIApplication) {
        openTheMoveSheetFromTheMenu(in: app)
        app.moveRow(drawer).tap()
        XCTAssertTrue(app.moveSheet.waitToGo(timeout: 5))
    }

    @MainActor private func openTheMoveSheet(forRow row: Int, in app: XCUIApplication) {
        rows(in: app).element(boundBy: row).press(forDuration: 1)
        openTheMoveSheetFromTheMenu(in: app)
    }

    @MainActor private func openTheMoveSheetFromTheMenu(in app: XCUIApplication) {
        let move = app.buttons[AccessibilityID.notesMove]
        XCTAssertTrue(move.waitToExist(timeout: 5), "the held note shows its menu")
        move.tap()
        XCTAssertTrue(app.moveSheet.waitToExist(timeout: 5))
    }
}

extension XCUIApplication {
    @MainActor fileprivate var moveSheet: XCUIElement {
        descendants(matching: .any)[AccessibilityID.move]
    }

    @MainActor fileprivate var drawerNameInTheSheet: XCUIElement {
        textFields[AccessibilityID.saveName]
    }

    @MainActor fileprivate func chip(_ drawer: String) -> XCUIElement {
        buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@ AND label == %@", AccessibilityID.saveDrawerPrefix, drawer)
        ).firstMatch
    }

    @MainActor fileprivate func moveRow(_ drawer: String) -> XCUIElement {
        buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", AccessibilityID.move, drawer)
        ).firstMatch
    }

    @MainActor fileprivate func startAddingADrawerInTheSheet() {
        let add = buttons[AccessibilityID.saveAdd]
        XCTAssertTrue(add.waitToExist(timeout: 5))
        add.tap()
        XCTAssertTrue(drawerNameInTheSheet.waitToExist(timeout: 5), "the new chip holds a field")
    }
}
