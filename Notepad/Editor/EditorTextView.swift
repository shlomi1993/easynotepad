import AppKit
import NotepadCore

/// The editor's text view: a plain-text `NSTextView` on TextKit 2 with
/// Notepad's context menu additions and file drops that open tabs.
final class EditorTextView: NSTextView {
    weak var tab: TabModel?

    /// Set when TextKit 2 had to fall back to TextKit 1 (a bug; tests check it).
    private(set) var didFallBackToTextKit1 = false
    private var fallbackObserver: NSObjectProtocol?

    func observeTextKitFallback() {
        fallbackObserver = NotificationCenter.default.addObserver(
            forName: NSTextView.willSwitchToNSLayoutManagerNotification, object: self, queue: nil
        ) { [weak self] _ in
            self?.didFallBackToTextKit1 = true
            Log.file.fault("EditorTextView switched to TextKit 1")
        }
    }

    deinit {
        if let fallbackObserver { NotificationCenter.default.removeObserver(fallbackObserver) }
    }

    // MARK: Context menu

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu()
        guard let tab else { return menu }
        var index = 0
        func insert(_ item: NSMenuItem) {
            menu.insertItem(item, at: index)
            index += 1
        }
        let rtl = NSMenuItem(title: "Right-to-left reading order", action: #selector(toggleReadingOrder(_:)), keyEquivalent: "")
        rtl.target = self
        rtl.state = tab.direction == .rightToLeft ? .on : .off
        insert(rtl)
        let insertItem = NSMenuItem(title: "Insert Unicode control character", action: nil, keyEquivalent: "")
        insertItem.submenu = Self.controlCharacterMenu(target: self, action: #selector(insertControlCharacter(_:)))
        insert(insertItem)
        insert(.separator())
        return menu
    }

    static func controlCharacterMenu(target: AnyObject, action: Selector) -> NSMenu {
        let submenu = NSMenu(title: "Insert Unicode control character")
        let groups = [
            UnicodeControlCharacter.marks, UnicodeControlCharacter.embeddings, UnicodeControlCharacter.isolates,
            UnicodeControlCharacter.joiners,
        ]
        for (number, group) in groups.enumerated() {
            if number > 0 { submenu.addItem(.separator()) }
            for character in group {
                let item = NSMenuItem(title: character.menuTitle, action: action, keyEquivalent: "")
                item.target = target
                item.representedObject = character.rawValue
                submenu.addItem(item)
            }
        }
        return submenu
    }

    @objc func toggleReadingOrder(_ sender: Any?) {
        tab?.apply(.toggle)
    }

    @objc func insertControlCharacter(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? String else { return }
        insertText(value, replacementRange: selectedRange())
    }

    // MARK: Plain text paste and file drops

    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] {
        [.fileURL, .string]
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        if let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL], !urls.isEmpty {
            AppModel.shared.open(urls: urls, preferredWindow: window)
            return true
        }
        return super.performDragOperation(sender)
    }

    override func paste(_ sender: Any?) {
        pasteAsPlainText(sender)
    }

    // MARK: Caret movement
    //
    // TextKit 2's arrow-key navigation is unreliable at direction boundaries:
    // in "abc שלום 123", Right (visual) jumps from offset 3 to 9, and even
    // moveForward skips offset 4 (between the space and the Hebrew). The
    // editor therefore moves *logically* by composed character or word, with
    // Left and Right meaning backward and forward in LTR paragraphs and the
    // reverse in RTL paragraphs. This is Word's default ("Cursor movement:
    // Logical"); every position is reachable and Shift extends the selection
    // contiguously. See docs/parity.md.

    /// The fixed end of a keyboard-extended selection.
    private var selectionAnchor: Int?

    private var caretParagraphIsRightToLeft: Bool {
        guard let storage = textStorage, storage.length > 0 else {
            return baseWritingDirection == .rightToLeft
        }
        let fallback = tab?.direction ?? .leftToRight
        return DirectionStyler.paragraphDirection(at: selectedRange().location, in: storage, fallback: fallback) == .rightToLeft
    }

    /// The offset one composed character or word away from `point`.
    func logicalOffset(from point: Int, forward: Bool, byWord: Bool) -> Int {
        let string = self.string as NSString
        let length = string.length
        if byWord, let storage = textStorage {
            if forward {
                guard point < length else { return length }
                // Skip spaces, then to the end of the word.
                var index = point
                while index < length, Self.isWordSeparator(string.character(at: index)) { index += 1 }
                guard index < length else { return length }
                return min(length, max(index + 1, storage.nextWord(from: index, forward: true)))
            } else {
                guard point > 0 else { return 0 }
                var index = point
                while index > 0, Self.isWordSeparator(string.character(at: index - 1)) { index -= 1 }
                guard index > 0 else { return 0 }
                return max(0, min(index - 1, storage.nextWord(from: index, forward: false)))
            }
        }
        if forward {
            return point >= length ? length : NSMaxRange(string.rangeOfComposedCharacterSequence(at: point))
        }
        return point <= 0 ? 0 : string.rangeOfComposedCharacterSequence(at: point - 1).location
    }

    private static func isWordSeparator(_ unit: unichar) -> Bool {
        guard let scalar = Unicode.Scalar(unit) else { return false }
        return CharacterSet.whitespacesAndNewlines.contains(scalar) || CharacterSet.punctuationCharacters.contains(scalar)
    }

    private func moveLogically(forward: Bool, byWord: Bool, extending: Bool) {
        let selection = selectedRange()
        let end = NSMaxRange(selection)
        if extending {
            let anchor: Int
            if let known = selectionAnchor, known == selection.location || known == end {
                anchor = known
            } else {
                anchor = forward ? selection.location : end
            }
            let point = anchor == selection.location ? end : selection.location
            let target = logicalOffset(from: point, forward: forward, byWord: byWord)
            selectionAnchor = anchor
            setSelectedRange(NSRange(location: min(anchor, target), length: abs(target - anchor)))
            scrollRangeToVisible(NSRange(location: target, length: 0))
        } else {
            selectionAnchor = nil
            let target: Int
            if selection.length > 0 && !byWord {
                target = forward ? end : selection.location  // collapse, as macOS does
            } else {
                target = logicalOffset(from: forward ? end : selection.location, forward: forward, byWord: byWord)
            }
            setSelectedRange(NSRange(location: target, length: 0))
            scrollRangeToVisible(NSRange(location: target, length: 0))
        }
    }

    override func moveForward(_ sender: Any?) { moveLogically(forward: true, byWord: false, extending: false) }
    override func moveBackward(_ sender: Any?) { moveLogically(forward: false, byWord: false, extending: false) }
    override func moveForwardAndModifySelection(_ sender: Any?) { moveLogically(forward: true, byWord: false, extending: true) }
    override func moveBackwardAndModifySelection(_ sender: Any?) { moveLogically(forward: false, byWord: false, extending: true) }
    override func moveWordForward(_ sender: Any?) { moveLogically(forward: true, byWord: true, extending: false) }
    override func moveWordBackward(_ sender: Any?) { moveLogically(forward: false, byWord: true, extending: false) }
    override func moveWordForwardAndModifySelection(_ sender: Any?) { moveLogically(forward: true, byWord: true, extending: true) }
    override func moveWordBackwardAndModifySelection(_ sender: Any?) { moveLogically(forward: false, byWord: true, extending: true) }

    override func moveRight(_ sender: Any?) {
        moveLogically(forward: !caretParagraphIsRightToLeft, byWord: false, extending: false)
    }

    override func moveLeft(_ sender: Any?) {
        moveLogically(forward: caretParagraphIsRightToLeft, byWord: false, extending: false)
    }

    override func moveRightAndModifySelection(_ sender: Any?) {
        moveLogically(forward: !caretParagraphIsRightToLeft, byWord: false, extending: true)
    }

    override func moveLeftAndModifySelection(_ sender: Any?) {
        moveLogically(forward: caretParagraphIsRightToLeft, byWord: false, extending: true)
    }

    override func moveWordRight(_ sender: Any?) {
        moveLogically(forward: !caretParagraphIsRightToLeft, byWord: true, extending: false)
    }

    override func moveWordLeft(_ sender: Any?) {
        moveLogically(forward: caretParagraphIsRightToLeft, byWord: true, extending: false)
    }

    override func moveWordRightAndModifySelection(_ sender: Any?) {
        moveLogically(forward: !caretParagraphIsRightToLeft, byWord: true, extending: true)
    }

    override func moveWordLeftAndModifySelection(_ sender: Any?) {
        moveLogically(forward: caretParagraphIsRightToLeft, byWord: true, extending: true)
    }

    override func moveToRightEndOfLine(_ sender: Any?) {
        caretParagraphIsRightToLeft ? moveToBeginningOfLine(sender) : moveToEndOfLine(sender)
    }

    override func moveToLeftEndOfLine(_ sender: Any?) {
        caretParagraphIsRightToLeft ? moveToEndOfLine(sender) : moveToBeginningOfLine(sender)
    }

    override func moveToRightEndOfLineAndModifySelection(_ sender: Any?) {
        caretParagraphIsRightToLeft ? moveToBeginningOfLineAndModifySelection(sender) : moveToEndOfLineAndModifySelection(sender)
    }

    override func moveToLeftEndOfLineAndModifySelection(_ sender: Any?) {
        caretParagraphIsRightToLeft ? moveToEndOfLineAndModifySelection(sender) : moveToBeginningOfLineAndModifySelection(sender)
    }

    // MARK: Deletion
    //
    // The native deletion keeps undo coalescing and deletes Hebrew points one
    // at a time, but TextKit 2 sometimes does nothing at a direction boundary
    // (Backspace after "א" in "abc אבג"). Fall back to a logical deletion then.

    override func deleteBackward(_ sender: Any?) {
        let selection = selectedRange()
        let before = string.utf16.count
        super.deleteBackward(sender)
        guard selection.length == 0, selection.location > 0, string.utf16.count == before else { return }
        let text = string as NSString
        let cluster = text.rangeOfComposedCharacterSequence(at: selection.location - 1)
        var range = cluster
        if cluster.length > 1, let last = text.substring(with: cluster).unicodeScalars.last,
            last.properties.generalCategory == .nonspacingMark
        {
            let length = String(last).utf16.count
            range = NSRange(location: NSMaxRange(cluster) - length, length: length)
        }
        deleteLogically(range)
    }

    override func deleteForward(_ sender: Any?) {
        let selection = selectedRange()
        let before = string.utf16.count
        super.deleteForward(sender)
        guard selection.length == 0, selection.location < before, string.utf16.count == before else { return }
        deleteLogically((string as NSString).rangeOfComposedCharacterSequence(at: selection.location))
    }

    override func deleteWordBackward(_ sender: Any?) {
        let selection = selectedRange()
        guard selection.length == 0 else { return super.deleteWordBackward(sender) }
        let target = logicalOffset(from: selection.location, forward: false, byWord: true)
        deleteLogically(NSRange(location: target, length: selection.location - target))
    }

    override func deleteWordForward(_ sender: Any?) {
        let selection = selectedRange()
        guard selection.length == 0 else { return super.deleteWordForward(sender) }
        let target = logicalOffset(from: selection.location, forward: true, byWord: true)
        deleteLogically(NSRange(location: selection.location, length: target - selection.location))
    }

    private func deleteLogically(_ range: NSRange) {
        guard range.length > 0, shouldChangeText(in: range, replacementString: "") else { return }
        textStorage?.replaceCharacters(in: range, with: "")
        didChangeText()
        setSelectedRange(NSRange(location: range.location, length: 0))
    }

    // MARK: Keys

    override func insertTab(_ sender: Any?) {
        insertText("\t", replacementRange: selectedRange())
    }

    override func cancelOperation(_ sender: Any?) {
        // Escape closes the find bar, as in Notepad.
        if let owner = tab?.owner, owner.isFindVisible {
            owner.closeFind()
        } else {
            super.cancelOperation(sender)
        }
    }
}

/// Scroll view with ⌘-scroll and pinch zoom.
final class EditorScrollView: NSScrollView {
    var onZoom: ((_ steps: Int) -> Void)?
    private var accumulatedScroll: CGFloat = 0
    private var accumulatedMagnification: CGFloat = 0

    override func scrollWheel(with event: NSEvent) {
        guard event.modifierFlags.contains(.command) else {
            super.scrollWheel(with: event)
            return
        }
        // Trackpads deliver many small deltas; step every 4 points.
        accumulatedScroll += event.hasPreciseScrollingDeltas ? event.scrollingDeltaY / 4 : event.scrollingDeltaY
        let steps = Int(accumulatedScroll.rounded(.towardZero))
        if steps != 0 {
            accumulatedScroll -= CGFloat(steps)
            onZoom?(steps > 0 ? 1 : -1)
        }
        if event.phase == .ended || event.momentumPhase == .ended { accumulatedScroll = 0 }
    }

    override func magnify(with event: NSEvent) {
        accumulatedMagnification += event.magnification
        if abs(accumulatedMagnification) >= 0.1 {
            onZoom?(accumulatedMagnification > 0 ? 1 : -1)
            accumulatedMagnification = 0
        }
        if event.phase == .ended { accumulatedMagnification = 0 }
    }
}
