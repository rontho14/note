import NoteUI
import XCTest

@testable import NoteCore

nonisolated final class LaunchTests: XCTestCase {
    private let saveWait = Autosave.delay / .seconds(1) + 1

    @MainActor func testLaunchOpensABlankNoteThatKeepsWhatIsTyped() {
        let app = XCUIApplication()
        let text = app.textViews[AccessibilityID.writeText]
        app.launchWithNoNotes()

        XCTAssertEqual(text.value as? String, "")
        XCTAssertTrue(app.descendants(matching: .any)[AccessibilityID.write].exists)
        attachScreenshot(of: app, named: AccessibilityID.write)

        text.typeText("Hello, note")
        relaunchAfterSave(app)
        XCTAssertEqual(text.value as? String, "Hello, note")
        attachScreenshot(of: app, named: "\(AccessibilityID.write).reopened")

        erase("Hello, note", in: text)
        relaunchAfterSave(app)
        XCTAssertEqual(text.value as? String, "")
    }

    @MainActor private func relaunchAfterSave(_ app: XCUIApplication) {
        Thread.sleep(forTimeInterval: saveWait)
        app.relaunch()
    }

    @MainActor private func erase(_ shown: String, in text: XCUIElement) {
        text.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: shown.count))
    }
}
