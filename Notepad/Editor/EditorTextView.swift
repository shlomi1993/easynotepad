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
