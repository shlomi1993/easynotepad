import AppKit
import NotepadCore
import UniformTypeIdentifiers
import XCTest

@testable import Notepad

/// Files, encodings, find, status bar, zoom, and session in the real app.
final class EditorFeatureTests: XCTestCase {
    var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("EditorFeatureTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    // MARK: Files

    func testWindows1255FileRoundTripsByteForByte() throws {
        let url = directory.appendingPathComponent("hebrew.txt")
        let bytes = Data([0xF9, 0xEC, 0xE5, 0xED, 0x0D, 0x0A, 0x61, 0x62, 0x63, 0x0D, 0x0A])  // "שלום\r\nabc\r\n"
        try bytes.write(to: url)
        let h = TabHarness()
        let (decoded, modified) = try FileAccess.read(url, defaultLineEnding: .lf)
        h.tab.load(decoded, from: url, modificationDate: modified)
        XCTAssertEqual(h.tab.encoding, .windows1255)
        XCTAssertEqual(h.tab.lineEnding, .crlf)
        XCTAssertEqual(h.tab.text, "שלום\nabc\n")
        XCTAssertEqual(h.tab.displayName, "hebrew.txt")
        XCTAssertFalse(h.tab.isDirty)
        XCTAssertEqual(try h.tab.encodedData(), bytes)
    }

    func testEditSaveAndReadBack() throws {
        let url = directory.appendingPathComponent("out.txt")
        let h = TabHarness(text: "", direction: .rightToLeft)
        h.type("שלום")
        h.type("\nworld")
        XCTAssertTrue(h.tab.isDirty)
        h.tab.changeEncoding(.utf16LittleEndian)
        h.tab.changeLineEnding(.crlf)
        let modified = try FileAccess.write(try h.tab.encodedData(), to: url)
        h.tab.didSave(to: url, modificationDate: modified)
        XCTAssertFalse(h.tab.isDirty)
        let data = try Data(contentsOf: url)
        XCTAssertEqual(Array(data.prefix(2)), [0xFF, 0xFE])
        XCTAssertEqual(String(data: data.dropFirst(2), encoding: .utf16LittleEndian), "שלום\r\nworld")
        XCTAssertEqual(h.tab.direction, .rightToLeft, "direction is not stored in the file and survives saving")
    }

    func testLogDocumentGetsTimestampOnOpen() throws {
        let url = directory.appendingPathComponent("log.txt")
        try Data(".LOG\n".utf8).write(to: url)
        let h = TabHarness()
        let (decoded, modified) = try FileAccess.read(url, defaultLineEnding: .lf)
        h.tab.load(decoded, from: url, modificationDate: modified)
        XCTAssertTrue(h.tab.text.hasPrefix(".LOG\n"))
        XCTAssertGreaterThan(h.tab.text.count, 6)
        XCTAssertTrue(h.tab.isDirty)
    }

    func testTooLargeFileIsRefused() {
        XCTAssertEqual(FileAccess.maximumFileSize, 1_073_741_824)
        XCTAssertNotNil(FileAccess.Failure.tooLarge(2_000_000_000).errorDescription)
    }

    // MARK: Status bar

    func testStatusLineColumnAndCharacters() {
        let h = TabHarness(text: "ab\nשלום\n")
        h.select(5)
        h.tab.updateStatus()
        XCTAssertEqual(h.tab.status.caret, LineColumn(line: 2, column: 3))
        XCTAssertEqual(h.tab.status.characters, "8 characters")
        h.select(3, 4)
        h.tab.updateStatus()
        XCTAssertEqual(h.tab.status.characters, "4 of 8 characters")
    }

    func testLineColumnFollowsTheCaretEndOfASelection() {
        let h = TabHarness(text: "hello world\nsecond")
        h.select(8)
        h.tab.textView.moveBackwardAndModifySelection(nil)
        h.tab.textView.moveBackwardAndModifySelection(nil)
        h.tab.updateStatus()
        XCTAssertEqual(h.tab.textView.selectedRange(), NSRange(location: 6, length: 2))
        XCTAssertEqual(h.tab.status.caret, LineColumn(line: 1, column: 7), "Shift+Left: the caret is at the start")
        h.tab.textView.moveForwardAndModifySelection(nil)
        h.tab.textView.moveForwardAndModifySelection(nil)
        h.tab.textView.moveForwardAndModifySelection(nil)
        h.tab.updateStatus()
        XCTAssertEqual(h.tab.status.caret, LineColumn(line: 1, column: 10), "past the anchor: the caret is at the end")
        // A mouse drag upward from line 2 back into line 1.
        h.select(15)
        h.select(3, 12)
        h.tab.updateStatus()
        XCTAssertEqual(h.tab.status.caret, LineColumn(line: 1, column: 4))
        h.tab.textView.selectAll(nil)
        h.tab.updateStatus()
        XCTAssertEqual(h.tab.status.caret, LineColumn(line: 2, column: 7))
    }

    func testLineIndexStaysInSyncWhileTyping() {
        let h = TabHarness(text: "")
        h.type("one\ntwo\n")
        h.select(4)
        h.type("x\ny\n")
        XCTAssertEqual(h.tab.lineIndex, LineIndex(text: h.string))
        h.textView.selectAll(nil)
        h.textView.deleteBackward(nil)
        XCTAssertEqual(h.tab.lineIndex, LineIndex(text: h.string))
    }

    func testZoomChangesFontSize() {
        let h = TabHarness(text: "abc")
        let base = h.textView.font!.pointSize
        h.tab.setZoom(h.tab.zoom.zoomedIn())
        XCTAssertEqual(h.tab.zoom.percent, 110)
        XCTAssertEqual(h.textView.font!.pointSize, base * 1.1, accuracy: 0.01)
        h.tab.setZoom(.actualSize)
        XCTAssertEqual(h.textView.font!.pointSize, base, accuracy: 0.01)
    }

    func testCommandScrollZooms() throws {
        let h = TabHarness(text: "abc")
        let event = try XCTUnwrap(
            CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: 3, wheel2: 0, wheel3: 0))
        event.flags = .maskCommand
        h.tab.scrollView.scrollWheel(with: try XCTUnwrap(NSEvent(cgEvent: event)))
        XCTAssertEqual(h.tab.zoom.percent, 110)
    }

    func testGoToLine() {
        let h = TabHarness(text: "a\nb\nc\nd")
        h.tab.goToLine(3)
        XCTAssertEqual(h.caret, 4)
        h.tab.goToLine(99)
        XCTAssertEqual(h.caret, 6)
    }

    func testInsertDateTime() {
        let h = TabHarness(text: "")
        h.tab.insertDateTime()
        XCTAssertFalse(h.tab.text.isEmpty)
        XCTAssertTrue(h.tab.isDirty)
    }

    func testUndoIsPerTab() {
        let a = TabHarness(text: "")
        let b = TabHarness(text: "")
        a.type("first")
        b.type("second")
        XCTAssertTrue(a.tab.undoManager.canUndo)
        a.tab.undoManager.undo()
        XCTAssertEqual(a.tab.text, "")
        XCTAssertEqual(b.tab.text, "second")
        XCTAssertTrue(a.textView.undoManager === a.tab.undoManager)
    }

    // MARK: Find

    func testFindAndReplaceThroughModel() {
        let model = WindowModel()
        let h = TabHarness(text: "שלום world שלום")
        model.addTab(h.tab)
        model.isFindVisible = true
        model.find.pattern = "שלום"
        XCTAssertTrue(model.find.findNext())
        XCTAssertEqual(h.textView.selectedRange(), NSRange(location: 0, length: 4))
        model.find.replacement = "hi"
        h.endEvent()
        model.find.replace()
        h.endEvent()
        XCTAssertEqual(h.tab.text, "hi world שלום")
        XCTAssertEqual(h.textView.selectedRange(), NSRange(location: 9, length: 4))
        model.find.replaceAll()
        XCTAssertEqual(h.tab.text, "hi world hi")
        model.find.refreshHighlights()
        XCTAssertEqual(model.find.matchCount, 0)
        XCTAssertEqual(model.find.message, "Replaced 1 occurrence", "the highlight refresh keeps the action's message")

        // Edits refresh the count.
        h.tab.replace(NSRange(location: 0, length: 0), with: "שלום ")
        XCTAssertEqual(model.find.message, "")
        model.find.refreshHighlights()
        XCTAssertEqual(model.find.matchCount, 1)
        XCTAssertEqual(model.find.message, "1 result")

        // Replace All is a single undo step.
        let other = WindowModel()
        let g = TabHarness(text: "a1 a2 a3 a4")
        other.addTab(g.tab)
        other.find.pattern = "a"
        other.find.replacement = "b"
        other.find.replaceAll()
        XCTAssertEqual(g.tab.text, "b1 b2 b3 b4")
        g.tab.undoManager.undo()
        XCTAssertEqual(g.tab.text, "a1 a2 a3 a4")
        model.find.pattern = "("
        model.find.options.useRegex = true
        XCTAssertFalse(model.find.findNext())
        XCTAssertTrue(model.find.isError)
        model.find.options.useRegex = false
        model.closeFind()
    }

    // MARK: Session

    func testSnapshotCapturesDirectionAndUnsavedText() {
        let h = TabHarness(text: "", direction: .rightToLeft)
        h.type("טיוטה")
        let snapshot = h.tab.snapshot()
        XCTAssertEqual(snapshot.direction, .rightToLeft)
        XCTAssertTrue(snapshot.isDirty)
        XCTAssertTrue(snapshot.needsStoredText)
        XCTAssertEqual(snapshot.selectionLocation, 5)
    }

    func testRestoreMetadata() {
        let h = TabHarness(text: "")
        let snapshot = TabSnapshot(
            displayName: "notes.txt", encoding: .windows1255, lineEnding: .crlf, direction: .rightToLeft, zoomPercent: 150)
        h.tab.restoreMetadata(from: snapshot)
        XCTAssertEqual(h.tab.displayName, "notes.txt")
        XCTAssertEqual(h.tab.encoding, .windows1255)
        XCTAssertEqual(h.tab.lineEnding, .crlf)
        XCTAssertEqual(h.tab.direction, .rightToLeft)
        XCTAssertEqual(h.tab.zoom.percent, 150)
    }

    func testShortcutSpecMapsToKeyboardShortcuts() {
        XCTAssertNotNil(ShortcutSpec.defaultLeftToRight.keyboardShortcut)
        XCTAssertNotNil(ShortcutSpec(key: "left", modifiers: [.control, .command]).keyboardShortcut)
        XCTAssertNotNil(ShortcutSpec(key: "f6", modifiers: []).keyboardShortcut)
        XCTAssertNil(ShortcutSpec(key: "bogus", modifiers: [.command]).keyboardShortcut)
    }

    func testPreferencesShortcutBinding() {
        let prefs = Preferences(defaults: UserDefaults(suiteName: "NotepadTests.prefs.\(UUID().uuidString)")!)
        XCTAssertEqual(prefs.shortcut(for: .rightToLeft), .defaultRightToLeft)
        XCTAssertEqual(prefs.setShortcut(ShortcutSpec(key: "q", modifiers: [.command]), for: .rightToLeft), .reservedBySystem)
        XCTAssertEqual(prefs.setShortcut(.defaultLeftToRight, for: .rightToLeft), .duplicate)
        XCTAssertNil(prefs.setShortcut(ShortcutSpec(key: "j", modifiers: [.control, .command]), for: .rightToLeft))
        XCTAssertEqual(prefs.shortcut(for: .rightToLeft).description, "⌃⌘J")
        let reloaded = Preferences(defaults: prefs.defaults)
        XCTAssertEqual(reloaded.shortcut(for: .rightToLeft).description, "⌃⌘J")
        reloaded.resetShortcut(.rightToLeft)
        XCTAssertEqual(reloaded.shortcut(for: .rightToLeft), .defaultRightToLeft)
    }

    func testInputSourceLanguageMapping() {
        XCTAssertEqual(InputSourceSwitcher.direction(forLanguage: "he"), .rightToLeft)
        XCTAssertEqual(InputSourceSwitcher.direction(forLanguage: "ar-SA"), .rightToLeft)
        XCTAssertEqual(InputSourceSwitcher.direction(forLanguage: "en"), .leftToRight)
        XCTAssertNotNil(InputSourceSwitcher.currentDirection(), "TIS works inside the sandbox without permissions")
    }

    // MARK: Tab dragging

    func testDraggedTabIsNotText() {
        let provider = TabBarView.dragItem(for: TabModel())
        XCTAssertEqual(provider.registeredTypeIdentifiers, [UTType.notepadTab.identifier])
        XCTAssertFalse(provider.hasItemConformingToTypeIdentifier(UTType.text.identifier), "dropping a tab must not insert text")
        XCTAssertFalse(UTType.notepadTab.conforms(to: .text))
    }

    // MARK: Unicode code conversion

    func testConvertUnicodeIsOneUndoableEdit() {
        let h = TabHarness(text: "x 5d0")
        h.select(5)
        XCTAssertTrue(h.tab.convertUnicode())
        XCTAssertEqual(h.tab.text, "x א")
        XCTAssertEqual(h.caret, 3)
        XCTAssertTrue(h.tab.isDirty)
        h.tab.undoManager.undo()
        XCTAssertEqual(h.tab.text, "x 5d0")
        h.select(0)
        XCTAssertFalse(h.tab.convertUnicode(), "nothing before the caret")
    }

    // MARK: Printing

    func testPrintHeaderAndFooterUseTheTemplates() {
        let view = PrintTextView(frame: NSRect(x: 0, y: 0, width: 400, height: 100))
        view.title = "notes.txt"
        view.headerTemplate = "&l&f&rPage &p"
        view.footerTemplate = ""
        let header = view.line(for: view.headerTemplate, page: 2)
        XCTAssertEqual(header.string, "notes.txt\t\tPage 2")
        let style = header.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        XCTAssertEqual(style?.tabStops.map(\.alignment), [.center, .right])
        XCTAssertEqual(view.pageFooter.length, 0, "an empty footer prints nothing")
        XCTAssertEqual(view.printJobTitle, "notes.txt")
    }

    func testPageSetupAccessoryStoresTemplates() {
        let h = TabHarness()
        let accessory = PageSetupAccessory(preferences: h.preferences)
        _ = accessory.view
        XCTAssertEqual(accessory.localizedSummaryItems().first?[.itemDescription], PageTemplate.defaultHeader)
        let fields = accessory.view.subviews.first?.subviews.compactMap { $0 as? NSTextField }.filter(\.isEditable) ?? []
        XCTAssertEqual(fields.count, 2)
        fields[0].stringValue = "&f — &d"
        accessory.viewWillDisappear()
        XCTAssertEqual(h.preferences.printHeader, "&f — &d")
    }
}
