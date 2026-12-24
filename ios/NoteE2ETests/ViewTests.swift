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
        XCTAssertTrue(page[AccessibilityID.viewHeading].waitToExist(timeout: 5))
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
        XCTAssertTrue(app.saveSheet.waitToExist(timeout: 5))
        app.textFields[AccessibilityID.save.title].typeText("Trip\n")
        XCTAssertTrue(app.saveSheet.waitToGo(timeout: 5))
        rows(in: app).firstMatch.tap()

        let title = app.descendants(matching: .any)[AccessibilityID.viewTitle]
        XCTAssertTrue(title.waitToExist(timeout: 5))
        XCTAssertEqual(title.label, "Trip")
    }

    @MainActor func testABlankNoteShowsBlankPaperThatVoiceOverCanReach() {
        let app = XCUIApplication()
        app.launchWithNoNotes()

        app.swipeAlongTheStrip(.towardTheRightEnd)

        assertShown(AccessibilityID.view, in: app)
        let blank = app.descendants(matching: .any)[AccessibilityID.viewBlank]
        XCTAssertTrue(blank.waitToExist(timeout: 5))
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

        XCTAssertTrue(app.saveSheet.waitToExist(timeout: 5), "leaving write for notes still asks first")
    }

    @MainActor func testAFirstLinkTappedTenSecondsAfterViewArrivesOpensSafari() {
        openALinkOnView(pausingBeforeTheTap: 10)
    }

    @MainActor func testALinkOnViewIsUnderlinedAndATapHandsItToTheSystem() {
        openALinkOnView(pausingBeforeTheTap: 0)
    }

    @MainActor private func openALinkOnView(pausingBeforeTheTap pause: UInt32) {
        let app = XCUIApplication()
        app.launchWithNoNotes()
        app.textViews[AccessibilityID.writeText].typeText(
            "Reading\nThe essay is at https://example.com and worth a second look.\n\nDentist on 3 December 2026")

        app.swipeAlongTheStrip(.towardTheRightEnd)

        assertShown(AccessibilityID.view, in: app)
        let link = app.links["https://example.com"]
        XCTAssertTrue(link.waitToExist(timeout: 5), "the link is a link VoiceOver and taps can reach")
        attachScreenshot(of: app, named: "\(AccessibilityID.view).links")
        sleep(pause)
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        var taps: [String] = []
        for _ in 1...3 where safari.state != .runningForeground {
            let tapped = Date.now
            link.tap()
            let sent = Date.now
            let opened = waitUntil(timeout: 20) { safari.state == .runningForeground }
            taps.append("tapped \(tapped), sent \(sent), Safari \(opened ? "opened" : "not open") by \(Date.now)")
        }
        XCTAssertEqual(taps.count, 1, "one tap opens Safari: \(taps)")
    }

    @MainActor func testASavedNoteTappedInTheListOpensOnViewAtItsTopAndADraftOnWrite() {
        let app = XCUIApplication()
        app.launchWithNotesSeeded(1)
        app.textViews[AccessibilityID.writeText].paste(
            (1...40).map { "Line \($0) of the saved note, long enough to be read as a paragraph." }
                .joined(separator: "\n"), in: app)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        app.saveThroughTheSheet()
        _ = waitForRows(2, in: app)

        rows(in: app).element(boundBy: 0).tap()

        assertShown(AccessibilityID.view, in: app)
        XCTAssertTrue(
            onScreen(paragraph("Line 1 of the saved note, long enough to be read as a paragraph.", in: app), in: app),
            "a saved note opens at its top")

        app.swipeAlongTheStrip(.towardTheLeftEnd)
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        _ = waitForRows(2, in: app)
        rows(in: app).element(boundBy: 1).tap()

        assertShown(AccessibilityID.write, in: app)
    }

    @MainActor func testThePlaceInTheTextCarriesOverBetweenWriteAndView() throws {
        let app = XCUIApplication()
        let text = app.textViews[AccessibilityID.writeText]
        app.launchWithNoNotes()
        text.paste(
            (1...60).map { "Line \($0) of a long note, long enough to be a paragraph." }.joined(separator: "\n"),
            in: app)

        app.swipeAlongTheStrip(.towardTheRightEnd)

        assertShown(AccessibilityID.view, in: app)
        XCTAssertTrue(
            onScreen(paragraph("Line 60 of a long note, long enough to be a paragraph.", in: app), in: app),
            "view opens on the caret's line")

        app.swipeDown()
        app.swipeDown()
        let shown = try XCTUnwrap(firstParagraphInsideTheWindow(in: app), "view shows a line of the note")
        attachScreenshot(of: app, named: "\(AccessibilityID.view).middle")
        app.swipeAlongTheStrip(.towardTheLeftEnd)
        app.waitForWriteScreen()
        text.typeText("X")

        let value = text.value as? String ?? ""
        XCTAssertTrue(
            value.contains("X" + shown),
            "the caret went to the start of \(shown), the first line view showed, but X landed in: \(value.split(separator: "\n").first { $0.contains("X") } ?? "")"
        )
        attachScreenshot(of: app, named: "\(AccessibilityID.write).place")
    }

    @MainActor private func paragraph(_ text: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: AccessibilityID.viewText)
            .matching(NSPredicate(format: "label == %@", text)).firstMatch
    }

    @MainActor private func firstParagraphInsideTheWindow(in app: XCUIApplication) -> String? {
        app.descendants(matching: .any).matching(identifier: AccessibilityID.viewText).allElementsBoundByIndex
            .first { isInsideTheWindow($0, of: app) }?.label
    }

    @MainActor private func onScreen(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        element.waitToExist(timeout: 5) && isInsideTheWindow(element, of: app)
    }
}
