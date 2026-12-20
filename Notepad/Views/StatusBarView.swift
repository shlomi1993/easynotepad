import AppKit
import NotepadCore
import SwiftUI

/// Ln/Col · characters | zoom · line ending · encoding · direction, as in
/// Windows 11 Notepad, plus the writing direction toggle.
struct StatusBarView: View {
    @ObservedObject var tab: TabModel
    @ObservedObject var status: TabStatus
    let app: AppModel

    var body: some View {
        HStack(spacing: 0) {
            item(status.caret.description, id: "status-position")
                .frame(minWidth: 110, alignment: .leading)
            separator
            item(status.characters, id: "status-characters")
            Spacer(minLength: 12)
            item(tab.zoom.label, id: "status-zoom")
                .frame(minWidth: 44)
            separator
            lineEndingMenu
            separator
            encodingMenu
            separator
            DirectionToggle(tab: tab, paragraphDirection: status.paragraphDirection)
        }
        .font(.system(size: 11))
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(Color(nsColor: .windowBackgroundColor))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Status bar")
    }

    private var separator: some View {
        Rectangle().fill(Color.secondary.opacity(0.35)).frame(width: 1, height: 13).padding(.horizontal, 8)
    }

    private func item(_ text: String, id: String) -> some View {
        Text(text)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .accessibilityIdentifier(id)
    }

    private var lineEndingMenu: some View {
        Menu {
            ForEach(LineEnding.allCases) { ending in
                Toggle(ending.displayName, isOn: Binding(get: { tab.lineEnding == ending }, set: { _ in tab.changeLineEnding(ending) }))
            }
            if tab.hadMixedLineEndings {
                Divider()
                Text("This file had mixed line endings; saving uses \(tab.lineEnding.displayName).")
            }
        } label: {
            Text(tab.lineEnding.displayName)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .controlSize(.small)
        .fixedSize()
        .help("Line ending")
        .accessibilityLabel("Line ending: \(tab.lineEnding.displayName)")
        .accessibilityIdentifier("status-line-ending")
    }

    private var encodingMenu: some View {
        Menu {
            Section("Save with encoding") {
                ForEach(TextEncoding.pickerOrder) { encoding in
                    Toggle(
                        encoding.displayName, isOn: Binding(get: { tab.encoding == encoding }, set: { _ in tab.changeEncoding(encoding) }))
                }
            }
            Section("Reopen with encoding") {
                ForEach(TextEncoding.pickerOrder) { encoding in
                    Button(encoding.displayName) { app.reopen(tab, with: encoding) }
                }
            }
            .disabled(tab.fileURL == nil)
        } label: {
            Text(tab.encoding.shortName)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .controlSize(.small)
        .fixedSize()
        .help("Encoding")
        .accessibilityLabel("Encoding: \(tab.encoding.displayName)")
        .accessibilityIdentifier("status-encoding")
    }
}

/// One-click direction toggle: "LTR →" or "← RTL".
struct DirectionToggle: View {
    @ObservedObject var tab: TabModel
    let paragraphDirection: WritingDirection
    /// Observed so the label and help follow Settings changes at once.
    @ObservedObject private var preferences = Preferences.shared

    var body: some View {
        Button {
            tab.apply(.toggle)
        } label: {
            HStack(spacing: 4) {
                if tab.direction == .rightToLeft {
                    Image(systemName: "arrow.left")
                    Text(label)
                } else {
                    Text(label)
                    Image(systemName: "arrow.right")
                }
            }
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 4).fill(Color.accentColor.opacity(tab.direction == .rightToLeft ? 0.22 : 0.10)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(
            "Writing direction. Click to switch (\(preferences.shortcut(for: .toggle))). Ctrl+Left Shift: left to right, Ctrl+Right Shift: right to left."
        )
        .accessibilityLabel("Writing direction: \(tab.direction.displayName)")
        .accessibilityHint("Switches the writing direction")
        .accessibilityIdentifier("status-direction")
    }

    private var label: String {
        if preferences.directionMode == .autoPerParagraph, paragraphDirection != tab.direction {
            return "\(tab.direction.shortLabel) · ¶ \(paragraphDirection.shortLabel)"
        }
        return tab.direction.shortLabel
    }
}
