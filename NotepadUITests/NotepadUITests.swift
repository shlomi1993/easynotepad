import CoreGraphics
import XCTest

/// End-to-end tests that drive the real, sandboxed app.
///
/// The app is sandboxed, so files are exchanged through its container: the app
/// writes them there (`-UITestSaveURL`) and the test runner reads them back.
/// macOS does not let the runner write into another app's container, so every
/// file the app opens was first saved by the app itself.
final class NotepadUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        app?.terminate()
    }

    // MARK: Helpers

    /// The app's sandbox temporary folder, seen from outside the sandbox.
    static var containerTemp: URL {
        let home = getpwuid(getuid()).flatMap { String(validatingUTF8: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        let url = URL(fileURLWithPath: home)
            .appendingPathComponent("Library/Containers/io.github.shlomi1993.Notepad/Data/tmp", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @discardableResult
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-UITesting", "-ApplePersistenceIgnoreState", "YES"] + extra
        app.launch()
        self.app = app
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 15))
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        return app
    }

    private var editor: XCUIElement { app.textViews.firstMatch }
    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    /// The encoding picker's text. macOS 15 reports it as the label, later
    /// versions as the title.
    private var encodingText: String {
        let picker = element("status-encoding")
        return [picker.title, picker.label, picker.value as? String ?? ""].first { !$0.isEmpty } ?? ""
    }

    /// Clicks the centre of `element` with a real mouse event. Controls in the
    /// title bar area fail XCUITest's accessibility hit test on macOS 15 even
    /// though mouse clicks reach them, so the test checks the click's effect.
    private func click(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).click()
    }
    private var directionToggle: XCUIElement { app.buttons["status-direction"] }

    private func assertDirection(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let expected = "Writing direction: \(name)"
        let predicate = NSPredicate(format: "label == %@", expected)
        let found = expectation(for: predicate, evaluatedWith: directionToggle)
        if XCTWaiter.wait(for: [found], timeout: 3) != .completed {
            XCTFail("status bar shows \"\(directionToggle.label)\", expected \"\(expected)\"", file: file, line: line)
        }
    }

    private func menu(_ title: String, _ item: String) {
        app.menuBars.menuBarItems[title].click()
        app.menuBars.menuItems[item].click()
    }

    // MARK: Tests

    func testCutAndPasteWithTheKeyboardAndMenu() {
        let pasteboard = NSPasteboard.general
        let saved = pasteboard.string(forType: .string)
        defer {
            pasteboard.clearContents()
            if let saved { pasteboard.setString(saved, forType: .string) }
        }
        launch()
        editor.click()
        editor.typeText("hello")
        editor.typeKey("a", modifierFlags: .command)
        editor.typeKey("x", modifierFlags: .command)
        XCTAssertEqual(editor.value as? String, "")
        editor.typeKey("v", modifierFlags: .command)
        XCTAssertEqual(editor.value as? String, "hello")
        menu("Edit", "Paste")
        XCTAssertEqual(editor.value as? String, "hellohello")
    }

    func testLaunchesWithOneUntitledTab() {
        launch()
        XCTAssertTrue(app.buttons["new-tab"].exists)
        assertDirection("Left to Right")
        XCTAssertEqual(element("status-position").value as? String, "Ln 1, Col 1")
    }

    func testTypeMixedTextAndSwitchDirectionThroughEveryControl() {
        launch()
        editor.click()
        editor.typeText("Hello שלום 123")
        XCTAssertEqual(editor.value as? String, "Hello שלום 123")

        menu("Format", "Right to Left")
        assertDirection("Right to Left")
        menu("Format", "Left to Right")
        assertDirection("Left to Right")

        directionToggle.click()
        assertDirection("Right to Left")
        directionToggle.click()
        assertDirection("Left to Right")

        app.buttons["toolbar-rtl"].click()
        assertDirection("Right to Left")
        app.buttons["toolbar-ltr"].click()
        assertDirection("Left to Right")

        editor.typeKey("r", modifierFlags: [.control, .command])
        assertDirection("Right to Left")
        editor.typeKey("l", modifierFlags: [.control, .command])
        assertDirection("Left to Right")
        editor.typeKey("t", modifierFlags: [.control, .command])
        assertDirection("Right to Left")

        // The text is untouched by direction changes.
        XCTAssertEqual(editor.value as? String, "Hello שלום 123")
    }

    func testDirectionIsPerTab() {
        launch()
        editor.click()
        menu("Format", "Right to Left")
        assertDirection("Right to Left")
        let tabs = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'tab-'"))
        XCTAssertEqual(tabs.count, 1)
        click(app.buttons["new-tab"])
        XCTAssertEqual(tabs.count, 2, "the + button opens a tab")
        assertDirection("Left to Right")
        click(tabs.element(boundBy: 0))
        assertDirection("Right to Left")
    }

    func testDragReordersTabsAndDoesNotInsertText() {
        launch()
        editor.click()
        editor.typeText("first")
        editor.typeKey("n", modifierFlags: .command)
        editor.typeText("second")
        let tabs = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'tab-'"))
        XCTAssertEqual(tabs.count, 2)
        let second = tabs.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let first = tabs.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5))
        let frame = app.windows.firstMatch.frame
        second.press(forDuration: 0.5, thenDragTo: first)
        XCTAssertEqual(app.windows.firstMatch.frame, frame, "dragging a tab must not move the window")
        click(tabs.element(boundBy: 0))
        XCTAssertEqual(editor.value as? String, "second", "the dragged tab moved to the front")
        click(tabs.element(boundBy: 1))
        XCTAssertEqual(editor.value as? String, "first")

        // Empty title bar space still moves the window.
        let empty = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0))
            .withOffset(CGVector(dx: 0, dy: 18))
        empty.press(forDuration: 0.3, thenDragTo: empty.withOffset(CGVector(dx: -60, dy: 30)))
        XCTAssertEqual(app.windows.firstMatch.frame.origin.x, frame.origin.x - 60, accuracy: 2, "the title bar drags the window")

        // A tab dropped on the editor is not pasted as text.
        let target = editor.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        tabs.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.5, thenDragTo: target)
        click(tabs.element(boundBy: 1))
        XCTAssertEqual(editor.value as? String, "first")
    }

    /// Window tiling needs a movable window; the tab bar must not break it.
    func testWindowTilingWorks() {
        launch()
        let before = app.windows.firstMatch.frame
        app.menuBars.menuBarItems["Window"].click()
        let move = app.menuBars.menuBarItems["Window"].menuItems["Move & Resize"]
        guard move.exists else {
            app.typeKey(.escape, modifierFlags: [])
            return  // macOS 14 has no tiling menu
        }
        move.hover()
        move.menuItems["Left"].click()
        let moved = NSPredicate { _, _ in self.app.windows.firstMatch.frame != before }
        wait(for: [expectation(for: moved, evaluatedWith: nil)], timeout: 5)
    }

    func testSaveWritesUTF8AndReopenRestoresText() throws {
        let url = Self.containerTemp.appendingPathComponent("uitest-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: url) }
        launch(["-UITestSaveURL", url.path])
        editor.click()
        editor.typeText("abc\rשלום עולם")
        editor.typeKey("s", modifierFlags: .command)

        let data = try waitForFile(url)
        XCTAssertEqual(data.prefix(3), Data([0x61, 0x62, 0x63]), "UTF-8 without a BOM by default")
        XCTAssertEqual(String(data: data, encoding: .utf8), "abc\nשלום עולם", "new documents use LF on macOS")
        app.terminate()

        launch(["-UITestOpenURL", url.path])
        editor.typeKey("o", modifierFlags: .command)
        let reopened = NSPredicate(format: "value == %@", "abc\nשלום עולם")
        wait(for: [expectation(for: reopened, evaluatedWith: app.textViews.firstMatch)], timeout: 5)
        XCTAssertEqual(encodingText, "Encoding: UTF-8")
    }

    private func waitForFile(_ url: URL) throws -> Data {
        let deadline = Date().addingTimeInterval(5)
        while !FileManager.default.fileExists(atPath: url.path), Date() < deadline { usleep(100_000) }
        usleep(200_000)
        return try Data(contentsOf: url)
    }

    func testSaveAsWindows1255AndReopenDetectsIt() throws {
        let url = Self.containerTemp.appendingPathComponent("uitest-1255-\(UUID().uuidString).txt")
        defer { try? FileManager.default.removeItem(at: url) }
        launch(["-UITestSaveURL", url.path])
        editor.click()
        editor.typeText("שלום")
        element("status-encoding").click()
        app.menuItems["Hebrew (Windows-1255)"].firstMatch.click()
        XCTAssertEqual(encodingText, "Encoding: Hebrew (Windows-1255)")
        editor.typeKey("s", modifierFlags: .command)
        XCTAssertEqual(try waitForFile(url), Data([0xF9, 0xEC, 0xE5, 0xED]), "\"שלום\" in Windows-1255")
        app.terminate()

        launch(["-UITestOpenURL", url.path])
        editor.typeKey("o", modifierFlags: .command)
        let decoded = NSPredicate(format: "value == %@", "שלום")
        wait(for: [expectation(for: decoded, evaluatedWith: app.textViews.firstMatch)], timeout: 5)
        XCTAssertEqual(encodingText, "Encoding: Hebrew (Windows-1255)")
    }

    /// Synthesizes the physical chord with CGEvent through the HID event tap,
    /// the closest a test can get to real keys. XCUIElement cannot press a
    /// modifier alone, and posting HID events requires the test runner to have
    /// the Accessibility (post event) permission; without it the test is
    /// skipped, and the chord is then covered only by the hosted unit tests.
    func testPhysicalChordViaCGEvent() throws {
        launch()
        editor.click()
        guard CGPreflightPostEventAccess() else {
            throw XCTSkip("The test runner may not post HID events (Privacy & Security > Accessibility).")
        }
        Self.postChord(shift: .right)
        assertDirection("Right to Left")
        usleep(300_000)  // beyond the 120 ms debounce
        Self.postChord(shift: .left)
        assertDirection("Left to Right")
    }

    enum Side { case left, right }

    static func postChord(shift side: Side) {
        let source = CGEventSource(stateID: .hidSystemState)
        let control: UInt64 = CGEventFlags.maskControl.rawValue | 0x0000_0001  // NX_DEVICELCTLKEYMASK
        let shiftDevice: UInt64 = side == .left ? 0x0000_0002 : 0x0000_0004
        let shiftKey: CGKeyCode = side == .left ? 56 : 60
        let steps: [(CGKeyCode, UInt64)] = [
            (59, control),
            (shiftKey, control | CGEventFlags.maskShift.rawValue | shiftDevice),
            (shiftKey, control),
            (59, 0),
        ]
        for (key, flags) in steps {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true) else { continue }
            event.type = .flagsChanged
            event.flags = CGEventFlags(rawValue: flags | 0x100)  // NX_NONCOALSESCEDMASK
            event.post(tap: .cghidEventTap)
            usleep(40_000)
        }
    }

    // MARK: Screenshots

    /// Captures the window in light and dark appearance with mixed text in LTR
    /// and RTL, as test attachments (scripts/screenshots.sh exports them).
    func testCaptureScreenshots() throws {
        for theme in ["light", "dark"] {
            let sample = Self.containerTemp.appendingPathComponent("Writing direction.txt")
            try? FileManager.default.removeItem(at: sample)
            launch(["-np.theme", theme, "-UITestSaveURL", sample.path])
            editor.click()
            editor.typeText(Self.screenshotText.replacingOccurrences(of: "\n", with: "\r"))
            // After a long typeText XCUITest can lose the editor element, so
            // send the shortcut to the app.
            app.typeKey("s", modifierFlags: .command)
            XCTAssertTrue(app.descendants(matching: .any)["tab-Writing direction.txt"].waitForExistence(timeout: 5))
            app.typeKey(.upArrow, modifierFlags: .command)
            save(screenshot: "\(theme)-ltr")
            menu("Format", "Right to Left")
            assertDirection("Right to Left")
            save(screenshot: "\(theme)-rtl")
            app.terminate()
            try? FileManager.default.removeItem(at: sample)
        }
    }

    static let screenshotText = """
        Writing direction demo: Ctrl + Left Shift for LTR, Ctrl + Right Shift for RTL.
        שלום עולם! זוהי פסקה בעברית עם סימני פיסוק.
        Mixed: the Hebrew word שלום means "peace", and 2026 is a year.
        טקסט מעורב: הפקודה git commit -m "fix" רצה ב-12:30, והמחיר ₪1,250.00.
        Numbers and brackets: (123) [456] {789} — 3.14, -42, 1/2.
        """

    private func save(screenshot name: String) {
        let shot = app.windows.firstMatch.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
