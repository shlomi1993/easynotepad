import AppKit
import NotepadCore
import SwiftUI

/// An editor window: an `NSWindow` hosting the SwiftUI chrome around the
/// active tab's text view.
final class WindowController: NSWindowController, NSWindowDelegate {
    let model: WindowModel
    static let tabBarHeight: CGFloat = 40

    init(model: WindowModel, frame: NSRect?) {
        self.model = model
        let window = NSWindow(
            contentRect: frame ?? NSRect(x: 0, y: 0, width: 900, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        // An empty compact toolbar makes the title bar 40 pt tall with the
        // window buttons centred, so the tab strip can live in it.
        let toolbar = NSToolbar(identifier: "NotepadTitlebar")
        toolbar.showsBaselineSeparator = false
        window.toolbar = toolbar
        window.toolbarStyle = .unifiedCompact
        window.tabbingMode = .disallowed
        // The tab strip lives in the title bar, and AppKit would move the
        // window when a drag starts on a tab (the views inside SwiftUI's
        // scroll view allow it). Window drags come only from empty title bar
        // space instead, through WindowDragArea.
        window.isMovable = false
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.minSize = NSSize(width: 420, height: 260)
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("")
        window.title = "Untitled"
        window.setAccessibilityIdentifier("notepad-window")
        super.init(window: window)
        window.delegate = self
        model.window = window
        let root = MainWindowView(model: model, app: AppModel.shared, preferences: .shared)
        let hosting = NSHostingView(rootView: root)
        hosting.sizingOptions = []
        window.contentView = hosting
        if frame == nil { window.center() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    // MARK: NSWindowDelegate

    func windowDidBecomeKey(_ notification: Notification) {
        AppModel.shared.windowDidBecomeKey(self)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        AppModel.shared.windowShouldClose(self)
    }

    func windowWillClose(_ notification: Notification) {
        AppModel.shared.windowWillClose(self)
    }

    func windowDidMove(_ notification: Notification) {
        AppModel.shared.scheduleSessionSave()
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        AppModel.shared.scheduleSessionSave()
    }

    var frameSnapshot: WindowFrame? {
        guard let frame = window?.frame else { return nil }
        return WindowFrame(x: frame.origin.x, y: frame.origin.y, width: frame.width, height: frame.height)
    }
}
