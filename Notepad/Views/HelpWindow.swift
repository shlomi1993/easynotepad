import AppKit
import NotepadCore
import SwiftUI

/// Help → Keyboard Shortcuts.
enum HelpWindow {
    private static var window: NSWindow?

    static func show() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            return
        }
        let hosting = NSHostingController(rootView: ShortcutsHelpView(preferences: .shared))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Keyboard Shortcuts"
        window.styleMask = [.titled, .closable, .resizable]
        window.isReleasedWhenClosed = false
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
    }
}

struct ShortcutsHelpView: View {
    @ObservedObject var preferences: Preferences

    private var sections: [(String, [(String, String)])] {
        [
            (
                "Writing direction",
                [
                    ("Left to right", "Ctrl + Left Shift (press and release), or \(preferences.shortcut(for: .leftToRight))"),
                    ("Right to left", "Ctrl + Right Shift (press and release), or \(preferences.shortcut(for: .rightToLeft))"),
                    ("Toggle direction", "\(preferences.shortcut(for: .toggle)), or click the direction in the status bar"),
                ]
            ),
            (
                "Files and tabs",
                [
                    ("New tab", "⌘N"), ("New window", "⇧⌘N"), ("Open", "⌘O"), ("Save", "⌘S"), ("Save as", "⇧⌘S"),
                    ("Save all", "⌥⌘S"), ("Print", "⌘P"), ("Close tab", "⌘W"), ("Close window", "⇧⌘W"),
                    ("Next / previous tab", "⌃⇥ / ⌃⇧⇥"), ("Go to tab 1–8, last tab", "⌘1–⌘8, ⌘9"),
                ]
            ),
            (
                "Editing",
                [
                    ("Find", "⌘F"), ("Find next / previous", "⌘G / ⇧⌘G, or F3 / ⇧F3"), ("Replace", "⌥⌘F"),
                    ("Go to line", "⌘L"), ("Time/Date", "F5"),
                    ("Hex code ↔ character (5D0 ↔ א)", "⌃⌥X"), ("Undo / redo", "⌘Z / ⇧⌘Z"), ("Font", "⌘T"),
                ]
            ),
            (
                "View",
                [("Zoom in / out", "⌘+ / ⌘−, or ⌘-scroll"), ("Restore zoom", "⌘0"), ("Word wrap", "⌥⌘Z")]
            ),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(sections, id: \.0) { section in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(section.0).font(.headline)
                        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 4) {
                            ForEach(section.1, id: \.0) { row in
                                GridRow {
                                    Text(row.0)
                                    Text(row.1).foregroundStyle(.secondary).textSelection(.enabled)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .frame(minWidth: 520, minHeight: 460)
    }
}
