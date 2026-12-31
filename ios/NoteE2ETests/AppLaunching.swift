import NoteUI
import UIKit
import XCTest

@MainActor func waitUntil(timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
    let deadline = Date.now.addingTimeInterval(timeout)
    while !condition() {
        if Date.now >= deadline {
            return false
        }
        Thread.sleep(forTimeInterval: 0.1)
    }
    return true
}

extension XCUIElement {
    @MainActor func waitToExist(timeout: TimeInterval) -> Bool {
        waitUntil(timeout: timeout) { exists }
    }

    @MainActor func waitToGo(timeout: TimeInterval) -> Bool {
        waitUntil(timeout: timeout) { !exists }
    }

    @MainActor func clearAndType(_ text: String) {
        let current = value as? String ?? ""
        typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count) + text)
    }

    @MainActor func paste(_ text: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        UIPasteboard.general.string = text
        press(forDuration: 1)
        let paste = app.menuItems["Paste"]
        XCTAssertTrue(paste.waitToExist(timeout: 5), "holding the text view offers Paste", file: file, line: line)
        paste.tap()
        XCTAssertTrue(
            waitUntil(timeout: 5) { value as? String == text }, "the text was pasted", file: file, line: line)
    }
}

extension XCUIApplication {
    @MainActor func launchWithNoNotes(file: StaticString = #filePath, line: UInt = #line) {
        launchOnce(with: ["-reset-storage"], file: file, line: line)
    }

    @MainActor func launchWithNotesSeeded(_ count: Int, file: StaticString = #filePath, line: UInt = #line) {
        launchOnce(with: ["-reset-storage", "-seed-notes", String(count)], file: file, line: line)
    }

    @MainActor func launchWithTrashSeeded(_ notes: String, file: StaticString = #filePath, line: UInt = #line) {
        launchOnce(with: ["-reset-storage", "-seed-trash", notes], file: file, line: line)
    }

    @MainActor func launchWithNoNotesFailingSaves(_ count: Int, file: StaticString = #filePath, line: UInt = #line) {
        launchOnce(with: ["-reset-storage", "-fail-saves", String(count)], file: file, line: line)
    }

    @MainActor func launchWithADamagedDatabase() {
        launchArguments = ["-reset-storage", "-damage-storage"]
        launch()
        launchArguments = []
    }

    @MainActor private func launchOnce(with arguments: [String], file: StaticString, line: UInt) {
        launchArguments = arguments
        launch()
        launchArguments = []
        waitForWriteScreen(file: file, line: line)
    }

    @MainActor func relaunch(file: StaticString = #filePath, line: UInt = #line) {
        terminate()
        launch()
        waitForWriteScreen(file: file, line: line)
    }

    @MainActor func waitForWriteScreen(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(textViews[AccessibilityID.writeText].waitToExist(timeout: 5), file: file, line: line)
        XCTAssertTrue(
            keyboards.firstMatch.waitToExist(timeout: 5), "the keyboard came up without a tap", file: file,
            line: line)
    }
}

extension XCUIApplication {
    enum StripDirection {
        case towardTheLeftEnd, towardTheRightEnd
    }

    @MainActor func swipeAlongTheStrip(_ direction: StripDirection) {
        let (from, to): (CGFloat, CGFloat) = direction == .towardTheLeftEnd ? (0.1, 0.9) : (0.9, 0.1)
        coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.3))
            .press(forDuration: 0, thenDragTo: coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.3)))
    }

    @MainActor func drag(_ row: XCUIElement, onto target: XCUIElement) {
        drag(row, to: target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
    }

    @MainActor func drag(_ row: XCUIElement, to spot: XCUICoordinate) {
        row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.6, thenDragTo: spot, withVelocity: .slow, thenHoldForDuration: 1)
    }

    @MainActor var undoButton: XCUIElement {
        buttons[AccessibilityID.notesUndo]
    }

    @MainActor var trashButton: XCUIElement {
        buttons[AccessibilityID.drawersTrash]
    }

    @MainActor var unsortedRow: XCUIElement {
        buttons[AccessibilityID.drawersUnsorted]
    }

    @MainActor var notesInOpenDrawers: XCUIElementQuery {
        buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.drawersNotePrefix))
    }

    @MainActor var saveSheet: XCUIElement {
        descendants(matching: .any)[AccessibilityID.save.sheet]
    }

    @MainActor func saveThroughTheSheet(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(saveSheet.waitToExist(timeout: 5), "the save sheet came up", file: file, line: line)
        buttons[AccessibilityID.save.confirm].tap()
        XCTAssertTrue(saveSheet.waitToGo(timeout: 5), "the save sheet went", file: file, line: line)
        XCTAssertTrue(keyboards.firstMatch.waitToGo(timeout: 5), "its keyboard went", file: file, line: line)
    }
}

extension XCTestCase {
    @MainActor func rows(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.notesRowPrefix))
    }

    @MainActor func waitForRows(
        _ count: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) -> [String] {
        waitFor(rows(in: app), "\(count) rows", file: file, line: line) { $0.count == count }
    }

    @MainActor func waitForRows(
        _ count: Int, in app: XCUIApplication, firstContaining text: String, file: StaticString = #filePath,
        line: UInt = #line
    ) -> [String] {
        waitFor(rows(in: app), "\(count) rows, the first holding \(text)", file: file, line: line) { rows in
            rows.count == count && rows.firstMatch.label.contains(text)
        }
    }

    @MainActor func waitFor(
        _ rows: XCUIElementQuery, _ expected: String, file: StaticString = #filePath, line: UInt = #line,
        until settled: (XCUIElementQuery) -> Bool
    ) -> [String] {
        if !waitUntil(timeout: 10, { settled(rows) }) {
            XCTFail(
                "the list never showed \(expected): \(rows.allElementsBoundByIndex.map(\.label))", file: file,
                line: line)
        }
        return rows.allElementsBoundByIndex.map(\.label)
    }

    @MainActor func assertShown(
        _ screen: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let element = app.descendants(matching: .any)[screen]
        if !waitUntil(timeout: 5, { isInsideTheWindow(element, of: app) }) {
            XCTFail("\(screen) is not on screen", file: file, line: line)
        }
    }

    @MainActor func showDrawers(_ app: XCUIApplication) {
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.notes, in: app)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        assertShown(AccessibilityID.drawers, in: app)
    }

    @MainActor func editSavedNote(at row: Int, in app: XCUIApplication) {
        rows(in: app).element(boundBy: row).tap()
        assertShown(AccessibilityID.view, in: app)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        app.waitForWriteScreen()
        app.textViews[AccessibilityID.writeText].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
    }

    @MainActor func deleteRow(_ index: Int, in app: XCUIApplication) {
        rows(in: app).element(boundBy: index).press(forDuration: 1)
        let delete = app.buttons[AccessibilityID.notesDelete]
        XCTAssertTrue(delete.waitToExist(timeout: 5), "the held row shows its menu")
        attachScreenshot(of: app, named: "\(AccessibilityID.notes).menu")
        delete.tap()
    }

    @MainActor func restoreFirstRowAndCloseTheSheet(_ app: XCUIApplication) {
        let restore = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.trashRestorePrefix)
        ).firstMatch
        XCTAssertTrue(restore.waitToExist(timeout: 5))
        assertTouchTarget(restore)
        restore.tap()
        let sheet = app.descendants(matching: .any)[AccessibilityID.trash]
        sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02))
            .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.99)))
        XCTAssertTrue(sheet.waitToGo(timeout: 5), "the sheet went down")
    }

    @MainActor func isInsideTheWindow(_ element: XCUIElement, of app: XCUIApplication) -> Bool {
        app.windows.firstMatch.frame.contains(element.frame)
    }

    @MainActor func assertTouchTarget(
        _ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line
    ) {
        let size = element.frame.size
        XCTAssertGreaterThanOrEqual(size.width, 44, "\(element) is wide enough to tap", file: file, line: line)
        XCTAssertGreaterThanOrEqual(size.height, 44, "\(element) is tall enough to tap", file: file, line: line)
    }

    @MainActor func attachScreenshot(of app: XCUIApplication, named name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
