import NoteCore
import NoteUI
import XCTest

nonisolated final class SearchTests: XCTestCase {
    @MainActor func testTypingListsTheMatchingNotesAndOneOpensOnWriteAtItsMatch() {
        let app = XCUIApplication()
        let text = app.textViews[AccessibilityID.writeText]
        app.launchWithNotesSeeded(3)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        _ = waitForRows(3, in: app)

        app.searchBar.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitToExist(timeout: 5), "the keyboard came up")
        app.searchBar.typeText("long")

        let results = waitForResults(1, in: app)
        XCTAssertTrue(
            results[0].hasPrefix("Seeded 1 on one long line"), "the result reads its matched line: \(results)")
        attachScreenshot(of: app, named: AccessibilityID.notesSearch)

        resultRows(in: app).firstMatch.tap()
        assertShown(AccessibilityID.write, in: app)
        app.waitForWriteScreen()
        text.typeText("X")
        XCTAssertTrue(
            (text.value as? String)?.hasPrefix("Seeded 1 on one Xlong line") == true, "the caret was at the match")

        app.swipeAlongTheStrip(.towardTheLeftEnd)
        app.saveThroughTheSheet()
        assertShown(AccessibilityID.notes, in: app)
        XCTAssertEqual(app.searchBar.value as? String, "", "leaving notes emptied the bar")
        _ = waitForRows(3, in: app)
    }

    @MainActor func testAMisspelledWordListsItsCloseMatchesUnderAHeading() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(3)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        _ = waitForRows(3, in: app)

        app.searchBar.tap()
        app.searchBar.typeText("screem")

        let results = waitForResults(1, in: app)
        XCTAssertTrue(results[0].hasPrefix("…screen on one long line"), "the close match shows its line: \(results)")
        let heading = app.staticTexts[AccessibilityID.notesCloseMatch]
        XCTAssertTrue(heading.exists, "close match heads the results")
        XCTAssertEqual(heading.label, "close match")
        attachScreenshot(of: app, named: AccessibilityID.notesCloseMatch)
    }

    @MainActor func testAQueryNothingMatchesSaysSoAndEmptyingTheBarBringsTheListBack() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(3)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        _ = waitForRows(3, in: app)

        app.searchBar.tap()
        app.searchBar.typeText("zebra")
        XCTAssertTrue(app.staticTexts[AccessibilityID.notesNoMatch].waitToExist(timeout: 5))
        XCTAssertTrue(app.staticTexts["No notes match."].exists)
        attachScreenshot(of: app, named: AccessibilityID.notesNoMatch)

        app.searchBar.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "zebra".count))
        _ = waitForRows(3, in: app)
    }

    @MainActor func testMoreNotesMatchingThanTheLimitEndWithARowSayingSo() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(SearchResults.readLimit)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        _ = waitFor(rows(in: app), "a row") { $0.count >= 1 }

        app.searchBar.tap()
        app.searchBar.typeText("seeded")
        _ = waitFor(resultRows(in: app), "a result") { $0.count >= 1 }
        let more = app.staticTexts[AccessibilityID.notesMore]
        app.swipeUp(velocity: .fast)
        XCTAssertTrue(app.keyboards.firstMatch.waitToGo(timeout: 5), "scrolling took the keyboard down")
        // Each swipe waits for the list to stop, so a few hard flings reach the end sooner than many fast swipes.
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05))
        for _ in 0..<20 where !more.exists {
            start.press(
                forDuration: 0, thenDragTo: end, withVelocity: XCUIGestureVelocity(5_000), thenHoldForDuration: 0)
        }

        XCTAssertTrue(more.waitToExist(timeout: 5), "the last row says more notes match")
        XCTAssertTrue(app.staticTexts["More notes match. Type more to narrow."].exists)
    }

    @MainActor func testTypingInTheBarTakesTheUndoPillAwayAndTheNoteStaysInTheTrash() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(2)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        let labels = waitForRows(2, in: app)
        deleteRow(0, in: app)
        XCTAssertTrue(app.undoButton.waitToExist(timeout: 5))

        app.searchBar.tap()
        app.searchBar.typeText("s")

        XCTAssertTrue(app.undoButton.waitToGo(timeout: 5), "typing took the pill away")
        app.searchBar.typeText(XCUIKeyboardKey.delete.rawValue)
        XCTAssertEqual(waitForRows(1, in: app), [labels[1]])
    }

    /// The search results' rows, top first.
    @MainActor private func resultRows(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.notesResultPrefix))
    }

    /// Waits until the results show `count` rows, and returns their labels.
    @MainActor private func waitForResults(
        _ count: Int, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) -> [String] {
        waitFor(resultRows(in: app), "\(count) results", file: file, line: line) { $0.count == count }
    }
}

extension XCUIApplication {
    /// The notes screen's search field.
    @MainActor fileprivate var searchBar: XCUIElement {
        searchFields[AccessibilityID.notesSearch]
    }
}
