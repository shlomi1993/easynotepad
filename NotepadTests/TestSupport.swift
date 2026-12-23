import AppKit
import NotepadCore
import XCTest

@testable import Notepad

/// A tab hosted in an offscreen window, so TextKit 2 lays out for real.
final class TabHarness {
    let tab: TabModel
    let window: NSWindow
    let preferences: Preferences

    init(text: String = "", direction: WritingDirection = .leftToRight, mode: DirectionMode = .document, wrap: Bool = true) {
        let suite = "NotepadTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        preferences = Preferences(defaults: defaults)
        preferences.directionMode = mode
        preferences.wordWrap = wrap
        preferences.spellCheck = false
        tab = TabModel(direction: direction, preferences: preferences)
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        tab.scrollView.frame = window.contentView!.bounds
        tab.scrollView.autoresizingMask = [.width, .height]
        window.contentView!.addSubview(tab.scrollView)
        tab.applyWordWrap(wrap)
        tab.setText(text)
        window.makeFirstResponder(tab.textView)
        layout()
    }

    var textView: EditorTextView { tab.textView }
    var storage: NSTextStorage { tab.textStorage }
    var string: NSString { storage.string as NSString }

    /// Lays out the whole document when small, else only the viewport (as
    /// the app does while typing).
    func layout() {
        window.contentView?.layoutSubtreeIfNeeded()
        guard let layoutManager = textView.textLayoutManager else { return }
        if storage.length < 100_000 {
            layoutManager.ensureLayout(for: layoutManager.documentRange)
        } else {
            layoutManager.textViewportLayoutController.layoutViewport()
        }
    }

    /// Ends the current undo group, as the end of an event would.
    func endEvent() {
        textView.breakUndoCoalescing()
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }

    /// Runs the main loop until `condition` holds, for changes the app applies
    /// asynchronously. Gives up after `timeout` seconds; assert the result after.
    func wait(timeout: TimeInterval = 5, until condition: () -> Bool) {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition(), Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
    }

    /// Writing direction and alignment of every paragraph.
    func paragraphStyles() -> [(range: NSRange, direction: NSWritingDirection, alignment: NSTextAlignment)] {
        BidiAnalyzer.paragraphRanges(in: string).compactMap { range in
            guard range.location < storage.length else { return nil }
            let style = storage.attribute(.paragraphStyle, at: range.location, effectiveRange: nil) as? NSParagraphStyle
            return (range, style?.baseWritingDirection ?? .natural, style?.alignment ?? .natural)
        }
    }

    /// The on-screen rect of the character at a UTF-16 offset.
    func rect(ofCharacterAt offset: Int) -> NSRect? {
        guard let layoutManager = textView.textLayoutManager, let content = layoutManager.textContentManager,
            let range = FindModel.textRange(for: NSRange(location: offset, length: 1), in: content)
        else { return nil }
        var result: NSRect?
        layoutManager.enumerateTextSegments(in: range, type: .standard, options: []) { _, frame, _, _ in
            result = result.map { $0.union(frame) } ?? frame
            return true
        }
        return result
    }

    var containerWidth: CGFloat { textView.textContainer?.size.width ?? textView.bounds.width }

    func type(_ text: String) {
        textView.insertText(text, replacementRange: textView.selectedRange())
        layout()
    }

    func select(_ location: Int, _ length: Int = 0) {
        textView.setSelectedRange(NSRange(location: location, length: length))
    }

    var caret: Int { textView.selectedRange().location }
}

/// The shared bidi corpus (same strings as `CoreBidiCorpus` in the core tests).
enum BidiCorpus {
    static let strings: [String] = [
        "שלום עולם",
        "Hello world",
        "אני משתמש ב-macOS כל יום",
        "The word שלום means peace",
        "2024 היא שנה",
        "יש לי 3 תפוחים ו-12 אגסים",
        "התקשר ל-03-1234567 עכשיו",
        "(שלום) world",
        "זה (test) עובד",
        "שלום!",
        "מה זה macOS?",
        "בקרו ב-https://example.com/path?q=1 היום",
        "כתבו ל-user@example.com בבקשה",
        "https://example.co.il זה האתר",
        "",
        "12345",
        "--- שלום",
        "... hello",
        "• פריט ראשון",
        "\"ציטוט\" said",
        "שָׁלוֹם",
        "مرحبا بالعالم",
        "\u{200F}hello",
        "\u{2067}שלום\u{2069} hello",
        "😀 שלום",
    ]
}
