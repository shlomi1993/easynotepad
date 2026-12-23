import AppKit
import XCTest

@testable import Notepad

/// The Paste commands themselves, which always use the general pasteboard.
/// Its contents are put back after each test.
final class PasteTests: XCTestCase {
    private let pasteboard = NSPasteboard.general
    private var saved: [NSPasteboardItem] = []

    override func setUp() {
        saved = (pasteboard.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                if let data = item.data(forType: type) { copy.setData(data, forType: type) }
            }
            return copy
        }
        pasteboard.clearContents()
    }

    override func tearDown() {
        pasteboard.clearContents()
        pasteboard.writeObjects(saved)
        saved = []
    }

    private let commands: [(name: String, action: Selector)] = [
        ("Paste", #selector(NSText.paste(_:))),
        ("Paste and Match Style", #selector(NSTextView.pasteAsPlainText(_:))),
    ]

    func testPasteInsertsTextAtTheCaret() {
        pasteboard.setString("big ", forType: .string)
        for command in commands {
            let h = TabHarness(text: "hello world")
            h.select(6)
            h.textView.perform(command.action, with: nil)
            XCTAssertEqual(h.textView.string, "hello big world", command.name)
            XCTAssertEqual(h.caret, 10, command.name)
        }
    }

    func testPasteReplacesTheSelectionAndUndoes() {
        pasteboard.setString("שלום\nline", forType: .string)
        for command in commands {
            let h = TabHarness(text: "hello world")
            h.select(0, 5)
            h.textView.perform(command.action, with: nil)
            XCTAssertEqual(h.textView.string, "שלום\nline world", command.name)
            h.endEvent()
            h.textView.undoManager?.undo()
            XCTAssertEqual(h.textView.string, "hello world", command.name)
        }
    }

    func testPasteDropsFormatting() throws {
        let style: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: 40), .foregroundColor: NSColor.red]
        let bold = NSAttributedString(string: "bold", attributes: style)
        let rtf = try XCTUnwrap(bold.rtf(from: NSRange(location: 0, length: bold.length), documentAttributes: [:]))
        pasteboard.declareTypes([.rtf, .html, .string], owner: nil)
        pasteboard.setData(rtf, forType: .rtf)
        pasteboard.setString("<b>bold</b>", forType: .html)
        pasteboard.setString("bold", forType: .string)
        for command in commands {
            let h = TabHarness(text: "x")
            h.select(1)
            h.textView.perform(command.action, with: nil)
            XCTAssertEqual(h.textView.string, "xbold", command.name)
            let typed = h.storage.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
            let pasted = h.storage.attribute(.font, at: 2, effectiveRange: nil) as? NSFont
            XCTAssertEqual(pasted, typed, command.name)
            XCTAssertNotEqual(h.storage.attribute(.foregroundColor, at: 2, effectiveRange: nil) as? NSColor, .red, command.name)
        }
    }

    func testPasteConvertsWindowsLineEndings() {
        pasteboard.setString("a\r\nb\rc", forType: .string)
        for command in commands {
            let h = TabHarness(text: "")
            h.textView.perform(command.action, with: nil)
            XCTAssertEqual(h.textView.string, "a\nb\nc", command.name)
        }
    }

    func testCopiedFilePastesAsItsName() {
        pasteboard.declareTypes([.fileURL, .string], owner: nil)
        pasteboard.setString("file:///etc/hosts", forType: .fileURL)
        pasteboard.setString("hosts", forType: .string)
        let h = TabHarness(text: "")
        h.textView.paste(nil)
        XCTAssertEqual(h.textView.string, "hosts")
    }

    func testCutCopyAndPasteRoundTrip() {
        let h = TabHarness(text: "one two")
        h.select(0, 4)
        h.textView.cut(nil)
        XCTAssertEqual(h.textView.string, "two")
        h.select(3)
        h.textView.paste(nil)
        XCTAssertEqual(h.textView.string, "twoone ")
        h.select(0, 3)
        h.textView.copy(nil)
        h.select(7)
        h.textView.paste(nil)
        XCTAssertEqual(h.textView.string, "twoone two")
    }
}
