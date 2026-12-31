import NoteUI
import XCTest

nonisolated final class TrashTests: XCTestCase {
    @MainActor func testDeletingANoteFromTheListPutsItInTheTrashAndUndoBringsItBackInPlace() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(3)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        let labels = waitForRows(3, in: app)

        deleteRow(1, in: app)

        XCTAssertEqual(waitForRows(2, in: app), [labels[0], labels[2]])
        XCTAssertTrue(app.undoButton.waitToExist(timeout: 5))
        XCTAssertTrue(app.staticTexts["In the trash"].exists)
        assertTouchTarget(app.undoButton)
        attachScreenshot(of: app, named: AccessibilityID.notesUndo)

        app.undoButton.tap()

        XCTAssertEqual(waitForRows(3, in: app), labels, "the note is back in its place")
        XCTAssertTrue(app.undoButton.waitToGo(timeout: 5))
    }

    @MainActor func testLeavingNotesTakesThePillAwayAndTheNoteStaysInTheTrash() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(2)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        let labels = waitForRows(2, in: app)
        deleteRow(0, in: app)
        XCTAssertTrue(app.undoButton.waitToExist(timeout: 5))

        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.drawers, in: app)
        app.swipeAlongTheStrip(.towardTheRightEnd)
        assertShown(AccessibilityID.notes, in: app)

        XCTAssertFalse(app.undoButton.exists)
        XCTAssertEqual(waitForRows(1, in: app), [labels[1]])
    }

    @MainActor func testAnEmptyTrashShowsNoCountAndSaysSo() {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        showDrawers(app)

        XCTAssertEqual(app.trashButton.value as? String ?? "", "")
        app.trashButton.tap()

        XCTAssertTrue(app.staticTexts[AccessibilityID.trashEmpty].waitToExist(timeout: 5))
    }

    @MainActor func testTheTrashListsItsNotesWithTheDaysLeftAndRestoreBringsEachBackWithABubble() {
        let app = XCUIApplication()
        app.launchWithTrashSeeded("saved:1,draft:29")
        showDrawers(app)
        XCTAssertEqual(app.trashButton.value as? String, "2")
        XCTAssertEqual(app.unsortedRow.value as? String, "0")
        attachScreenshot(of: app, named: AccessibilityID.drawersTrash)

        app.trashButton.tap()
        let rows = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.trashRowPrefix))
        XCTAssertTrue(rows.firstMatch.waitToExist(timeout: 5))
        let labels = rows.allElementsBoundByIndex.map {
            $0.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
        }
        XCTAssertEqual(labels.count, 2)
        XCTAssertTrue(labels[0].contains("Trashed saved 1") && labels[0].contains("UNSORTED"), labels[0])
        XCTAssertTrue(labels[0].contains("29 days"), labels[0])
        XCTAssertTrue(labels[1].contains("Trashed draft 29") && labels[1].contains("DRAFT"), labels[1])
        XCTAssertTrue(labels[1].contains("1 day"), labels[1])
        attachScreenshot(of: app, named: AccessibilityID.trash)

        restoreFirstRowAndCloseTheSheet(app)
        XCTAssertTrue(app.staticTexts["Back in Unsorted"].waitToExist(timeout: 5))
        XCTAssertEqual(app.unsortedRow.value as? String, "1")
        XCTAssertEqual(app.trashButton.value as? String, "1")

        app.trashButton.tap()
        restoreFirstRowAndCloseTheSheet(app)
        XCTAssertTrue(app.staticTexts["Back as a draft"].waitToExist(timeout: 5))
        XCTAssertEqual(app.unsortedRow.value as? String, "2", "a draft counts too")
        XCTAssertEqual(app.trashButton.value as? String ?? "", "")

        app.swipeAlongTheStrip(.towardTheRightEnd)
        XCTAssertEqual(waitForRows(2, in: app).count, 2, "both notes are back in the list")
    }

    @MainActor func testANoteDroppedBesideTheTrashIsDeletedAndOneDroppedElsewhereStays() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(3)
        showDrawers(app)
        app.unsortedRow.tap()
        let labels = waitForNotesInDrawers(3, in: app)

        app.drag(app.notesInOpenDrawers.element(boundBy: 1), onto: app.unsortedRow)
        XCTAssertEqual(waitForNotesInDrawers(3, in: app), labels, "a drop on a drawer changes nothing")
        XCTAssertEqual(app.trashButton.value as? String ?? "", "")

        let besideTheTrash = app.trashButton.coordinate(withNormalizedOffset: CGVector(dx: -0.4, dy: 0.5))
        app.drag(app.notesInOpenDrawers.element(boundBy: 1), to: besideTheTrash)
        XCTAssertEqual(waitForNotesInDrawers(2, in: app), [labels[0], labels[2]])
        XCTAssertTrue(waitUntil(timeout: 5) { app.trashButton.value as? String == "1" })
        XCTAssertEqual(app.unsortedRow.value as? String, "2, open", "the drawer stays open")
        attachScreenshot(of: app, named: "\(AccessibilityID.drawersTrash).dragged")

        app.trashButton.tap()
        restoreFirstRowAndCloseTheSheet(app)
        XCTAssertEqual(waitForNotesInDrawers(3, in: app), labels, "the note is back in its place")
    }

    @MainActor func testANoteDraggedWhileADrawerIsNamedEndsTheNamingAndCanBeDroppedOnTheTrash() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(2)
        showDrawers(app)
        app.unsortedRow.tap()
        let labels = waitForNotesInDrawers(2, in: app)
        let trash = app.trashButton.frame
        let spot = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: trash.midX, dy: trash.midY))
        app.buttons[AccessibilityID.drawersAdd].tap()
        XCTAssertTrue(app.trashButton.waitToGo(timeout: 5), "the trash waits until the drawer is named")

        app.drag(app.notesInOpenDrawers.firstMatch, to: spot)

        XCTAssertEqual(waitForNotesInDrawers(1, in: app), [labels[1]])
        XCTAssertTrue(waitUntil(timeout: 5) { app.trashButton.exists && app.trashButton.value as? String == "1" })
    }

    @MainActor func testANotePastItsThirtyDaysIsGoneOnceTheAppComesBack() {
        let app = XCUIApplication()
        app.launchWithTrashSeeded("saved:31")

        XCUIDevice.shared.press(.home)
        app.activate()
        app.waitForWriteScreen()
        showDrawers(app)

        XCTAssertEqual(app.trashButton.value as? String ?? "", "")
    }

    @MainActor private func waitForNotesInDrawers(
        _ count: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) -> [String] {
        waitFor(app.notesInOpenDrawers, "\(count) notes in the open drawer", file: file, line: line) {
            $0.count == count
        }
    }
}
