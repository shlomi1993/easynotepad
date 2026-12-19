import AppKit
import NotepadCore
import SwiftUI

/// The row under the tabs. Windows 11 Notepad has its File/Edit/View menus
/// here; on macOS the menus live in the menu bar, so the row holds quick
/// actions, the direction buttons, and the Settings gear on the right.
struct ToolbarRowView: View {
    @ObservedObject var model: WindowModel
    @ObservedObject var tab: TabModel
    let app: AppModel

    var body: some View {
        HStack(spacing: 2) {
            toolButton("doc.badge.plus", "New tab (⌘N)", id: "toolbar-new") { app.newTab() }
            toolButton("folder", "Open (⌘O)", id: "toolbar-open") { app.openDocument() }
            toolButton("square.and.arrow.down", "Save (⌘S)", id: "toolbar-save") { app.save() }
            divider
            toolButton("magnifyingglass", "Find (⌘F)", id: "toolbar-find") { model.showFind(replace: false) }
            divider
            directionButton(.leftToRight, symbol: "text.alignleft")
            directionButton(.rightToLeft, symbol: "text.alignright")
            Spacer()
            SettingsLink {
                Image(systemName: "gearshape")
                    .font(.system(size: 13))
                    .frame(width: 28, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(ChromeButtonStyle())
            .help("Settings (⌘,)")
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 8)
        .frame(height: 32)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var divider: some View {
        Rectangle().fill(Color.secondary.opacity(0.3)).frame(width: 1, height: 16).padding(.horizontal, 6)
    }

    private func toolButton(_ symbol: String, _ help: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13))
                .frame(width: 28, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(ChromeButtonStyle())
        .help(help)
        .accessibilityLabel(String(help.prefix { $0 != "(" }).trimmingCharacters(in: .whitespaces))
        .accessibilityIdentifier(id)
    }

    private func directionButton(_ direction: WritingDirection, symbol: String) -> some View {
        let isOn = tab.direction == direction
        let shortcut = Preferences.shared.shortcut(for: direction == .leftToRight ? .leftToRight : .rightToLeft)
        let chord = direction == .leftToRight ? "Ctrl+Left Shift" : "Ctrl+Right Shift"
        return Button {
            tab.setDirection(direction)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                Text(direction.shortLabel).font(.system(size: 11, weight: .semibold))
            }
            .frame(height: 24)
            .padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 5).fill(isOn ? Color.accentColor.opacity(0.22) : Color.clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(ChromeButtonStyle())
        .help("\(direction.displayName) (\(shortcut), or \(chord))")
        .accessibilityLabel(direction.displayName)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(direction == .leftToRight ? "toolbar-ltr" : "toolbar-rtl")
    }
}
