import AppKit
import NotepadCore
import SwiftUI

/// The menu bar. Actions go to the active window's selected tab.
struct NotepadCommands: Commands {
    @ObservedObject var app: AppModel
    @ObservedObject var preferences: Preferences

    private var tab: TabModel? { app.activeTab }
    private var hasTab: Bool { tab != nil }

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Notepad for macOS") { AboutPanel.show() }
        }

        // MARK: File
        CommandGroup(replacing: .newItem) {
            Button("New Tab") { app.newTab() }
                .keyboardShortcut("n")
            Button("New Window") { app.newWindow() }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Button("Open…") { app.openDocument() }
                .keyboardShortcut("o")
            Menu("Open Recent") {
                ForEach(app.recentFiles.entries) { file in
                    Button(file.displayName) { app.openRecent(file) }
                }
                if !app.recentFiles.entries.isEmpty { Divider() }
                Button("Clear Menu") { app.clearRecentFiles() }
                    .disabled(app.recentFiles.entries.isEmpty)
            }
        }
        CommandGroup(replacing: .saveItem) {
            Button("Save") { app.save() }
                .keyboardShortcut("s")
                .disabled(!hasTab)
            Button("Save As…") { app.saveAs() }
                .keyboardShortcut("s", modifiers: [.command, .shift])
                .disabled(!hasTab)
            Button("Save All") { app.saveAll() }
                .keyboardShortcut("s", modifiers: [.command, .option])
                .disabled(!hasTab)
            Divider()
            Menu("Save with Encoding") {
                ForEach(TextEncoding.pickerOrder) { encoding in
                    Toggle(
                        encoding.displayName, isOn: Binding(get: { tab?.encoding == encoding }, set: { _ in tab?.changeEncoding(encoding) })
                    )
                }
            }
            .disabled(!hasTab)
            Menu("Reopen with Encoding") {
                ForEach(TextEncoding.pickerOrder) { encoding in
                    Button(encoding.displayName) { if let tab { app.reopen(tab, with: encoding) } }
                }
            }
            .disabled(tab?.fileURL == nil)
            Divider()
            Button("Close Tab") { app.closeTab() }
                .keyboardShortcut("w")
                .disabled(!hasTab)
            Button("Close Window") { app.closeWindow() }
                .keyboardShortcut("w", modifiers: [.command, .shift])
                .disabled(app.activeWindow == nil)
        }
        CommandGroup(replacing: .printItem) {
            Button("Page Setup…") { app.runPageSetup() }
                .keyboardShortcut("p", modifiers: [.command, .shift])
            Button("Print…") { app.printActiveTab() }
                .keyboardShortcut("p")
                .disabled(!hasTab)
        }

        // MARK: Edit
        CommandGroup(after: .pasteboard) {
            Divider()
            Button("Find…") { app.activeModel?.showFind(replace: false) }
                .keyboardShortcut("f")
                .disabled(!hasTab)
            Button("Find Next") { app.activeModel?.find.findNext(direction: .forward) }
                .keyboardShortcut("g")
                .disabled(!hasTab)
            Button("Find Previous") { app.activeModel?.find.findNext(direction: .backward) }
                .keyboardShortcut("g", modifiers: [.command, .shift])
                .disabled(!hasTab)
            Button("Replace…") { app.activeModel?.showFind(replace: true) }
                .keyboardShortcut("f", modifiers: [.command, .option])
                .disabled(!hasTab)
            Button("Go To Line…") { app.activeModel?.isGoToVisible = true }
                .keyboardShortcut("l")
                .disabled(!hasTab)
            Divider()
            Button("Convert Unicode Code") { tab?.convertUnicode() }
                .keyboardShortcut("x", modifiers: [.control, .option])
                .disabled(!hasTab)
            Button("Time/Date") { tab?.insertDateTime() }
                .keyboardShortcut(KeyboardShortcut(KeyEquivalent(Character(UnicodeScalar(NSF5FunctionKey)!)), modifiers: []))
                .disabled(!hasTab)
        }
        CommandGroup(replacing: .textEditing) {}

        // MARK: Format
        CommandMenu("Format") {
            directionButton(.leftToRight)
            directionButton(.rightToLeft)
            directionButton(.toggle)
            Divider()
            Toggle(
                "Auto Direction per Paragraph",
                isOn: Binding(
                    get: { preferences.directionMode == .autoPerParagraph },
                    set: { preferences.directionMode = $0 ? .autoPerParagraph : .document }))
            Toggle("Ctrl+Shift Direction Chords", isOn: $preferences.chordsEnabled)
            Divider()
            Menu("Insert Unicode Control Character") {
                controlCharacterButtons(UnicodeControlCharacter.marks)
                Divider()
                controlCharacterButtons(UnicodeControlCharacter.embeddings)
                Divider()
                controlCharacterButtons(UnicodeControlCharacter.isolates)
                Divider()
                controlCharacterButtons(UnicodeControlCharacter.joiners)
            }
            .disabled(!hasTab)
            Divider()
            Button("Font…") { app.showFontPanel() }
                .keyboardShortcut("t")
        }

        // MARK: View
        CommandGroup(before: .toolbar) {
            Menu("Zoom") {
                Button("Zoom In") { zoom { $0.zoomedIn() } }
                    .keyboardShortcut("+")
                Button("Zoom Out") { zoom { $0.zoomedOut() } }
                    .keyboardShortcut("-")
                Button("Restore Default Zoom") { zoom { _ in .actualSize } }
                    .keyboardShortcut("0")
            }
            .disabled(!hasTab)
            Toggle("Status Bar", isOn: $preferences.showStatusBar)
            Toggle("Toolbar", isOn: $preferences.showToolbar)
            Toggle("Word Wrap", isOn: $preferences.wordWrap)
                .keyboardShortcut("z", modifiers: [.option, .command])
            Toggle("Show Unicode Control Characters", isOn: $preferences.showControlCharacters)
            Divider()
        }

        // MARK: Window
        CommandGroup(before: .windowList) {
            Button("Show Next Tab") { app.activeModel?.selectNextTab(offset: 1) }
                .keyboardShortcut(.tab, modifiers: [.control])
            Button("Show Previous Tab") { app.activeModel?.selectNextTab(offset: -1) }
                .keyboardShortcut(.tab, modifiers: [.control, .shift])
            Menu("Select Tab") {
                ForEach(1..<10) { number in
                    Button(number == 9 ? "Last Tab" : "Tab \(number)") { app.activeModel?.selectTab(number: number) }
                        .keyboardShortcut(KeyEquivalent(Character("\(number)")))
                }
            }
            Divider()
        }

        // MARK: Help
        CommandGroup(replacing: .help) {
            Button("Keyboard Shortcuts") { HelpWindow.show() }
                .keyboardShortcut("/", modifiers: [.command])
        }
    }

    @ViewBuilder
    private func directionButton(_ command: DirectionShortcut) -> some View {
        let spec = preferences.shortcut(for: command)
        let button: some View = Group {
            switch command {
            case .leftToRight:
                Toggle(
                    command.title,
                    isOn: Binding(get: { tab?.direction == .leftToRight }, set: { _ in app.applyDirection(.set(.leftToRight)) }))
            case .rightToLeft:
                Toggle(
                    command.title,
                    isOn: Binding(get: { tab?.direction == .rightToLeft }, set: { _ in app.applyDirection(.set(.rightToLeft)) }))
            case .toggle:
                Button(command.title) { app.applyDirection(.toggle) }
            }
        }
        if let shortcut = spec.keyboardShortcut {
            button.keyboardShortcut(shortcut).disabled(!hasTab)
        } else {
            button.disabled(!hasTab)
        }
    }

    private func controlCharacterButtons(_ characters: [UnicodeControlCharacter]) -> some View {
        ForEach(characters) { character in
            Button(character.menuTitle) {
                guard let textView = tab?.textView else { return }
                textView.insertText(character.character, replacementRange: textView.selectedRange())
            }
        }
    }

    private func zoom(_ transform: (Zoom) -> Zoom) {
        guard let tab else { return }
        tab.setZoom(transform(tab.zoom))
    }
}

enum AboutPanel {
    static func show() {
        let credits = NSMutableAttributedString(
            string:
                "A plain-text editor with Ctrl+Shift writing direction switching.\n\n"
                + "Independent open-source project. Not affiliated with or endorsed by Microsoft or Apple.\n"
                + "MIT License.",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        credits.setAlignment(.center, range: NSRange(location: 0, length: credits.length))
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Notepad for macOS",
            .credits: credits,
        ])
        NSApp.activate(ignoringOtherApps: true)
    }
}
