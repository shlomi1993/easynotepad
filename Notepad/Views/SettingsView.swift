import AppKit
import NotepadCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        TabView {
            GeneralSettings(preferences: preferences)
                .tabItem { Label("General", systemImage: "gearshape") }
            EditorSettings(preferences: preferences)
                .tabItem { Label("Editor", systemImage: "textformat") }
            DirectionSettings(preferences: preferences)
                .tabItem { Label("Writing Direction", systemImage: "arrow.left.arrow.right") }
        }
        .frame(width: 560)
        .padding(.vertical, 8)
    }
}

private struct GeneralSettings: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        Form {
            Picker("App theme", selection: $preferences.theme) {
                ForEach(AppTheme.allCases) { Text($0.title).tag($0) }
            }
            Picker("When EasyNotepad starts", selection: $preferences.startup) {
                ForEach(StartupBehavior.allCases) { Text($0.title).tag($0) }
            }
            Picker("Opening files", selection: $preferences.openFilesIn) {
                ForEach(OpenFilesIn.allCases) { Text($0.title).tag($0) }
            }
            Section("New documents") {
                Picker("Encoding", selection: $preferences.defaultEncoding) {
                    ForEach(TextEncoding.pickerOrder) { Text($0.displayName).tag($0) }
                }
                Picker("Line ending", selection: $preferences.defaultLineEnding) {
                    ForEach(LineEnding.allCases) { Text($0.displayName).tag($0) }
                }
                Text("ANSI means \(TextEncoding.ansiCodePage().displayName) on this Mac (from your preferred language).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("Spelling") {
                Toggle("Spell check", isOn: $preferences.spellCheck)
                Toggle("Autocorrect", isOn: $preferences.autocorrect)
            }
        }
        .formStyle(.grouped)
    }
}

private struct EditorSettings: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        Form {
            LabeledContent("Font") {
                HStack {
                    Text(preferences.fontDisplayName)
                        .font(Font(preferences.editorFont))
                        .lineLimit(1)
                    Button("Change…") { AppModel.shared.showFontPanel() }
                    Button("Reset") {
                        preferences.fontName = nil
                        preferences.fontSize = 13
                    }
                }
            }
            LabeledContent("Hebrew preview") {
                Text("שלום, Hello 123")
                    .font(Font(preferences.editorFont))
                    .environment(\.layoutDirection, .rightToLeft)
            }
            Text(hebrewNote)
                .font(.caption)
                .foregroundStyle(.secondary)
            Toggle("Word wrap", isOn: $preferences.wordWrap)
            Toggle("Show status bar", isOn: $preferences.showStatusBar)
            Toggle("Show Unicode control characters", isOn: $preferences.showControlCharacters)
            Toggle("Show toolbar", isOn: $preferences.showToolbar)
        }
        .formStyle(.grouped)
    }

    private var hebrewNote: String {
        let font = preferences.editorFont
        let renderer = EditorFont.hebrewRenderingFontName(for: font) ?? "the system fallback"
        return "Hebrew is drawn with \(renderer)."
    }
}

private struct DirectionSettings: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        Form {
            Picker("Default direction for new documents", selection: $preferences.defaultDirection) {
                ForEach(WritingDirection.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            Picker("Apply direction to", selection: $preferences.directionMode) {
                Text("Whole document").tag(DirectionMode.document)
                Text("Each paragraph by its first strong character").tag(DirectionMode.autoPerParagraph)
            }
            Section {
                Toggle("Enable Ctrl+Shift direction chords", isOn: $preferences.chordsEnabled)
                Picker("Chord keys", selection: $preferences.chordMatching) {
                    Text("Either Ctrl + Left/Right Shift").tag(ChordMatching.windowsCompatible)
                    Text("Same side only: Left Ctrl+Left Shift, Right Ctrl+Right Shift").tag(ChordMatching.sameSideOnly)
                }
                .disabled(!preferences.chordsEnabled)
                Toggle("Right Option works as Right Control", isOn: $preferences.rightOptionAsControl)
                    .disabled(!preferences.chordsEnabled)
                Text(
                    "Press and release Control and Shift together, with no other key. Left Shift sets left to right, Right Shift sets right to left. Mac keyboards, including every MacBook, have Right Option where PC keyboards have Right Control, so Right Option + Right Shift works too."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            } header: {
                Text("Keyboard chords")
            }
            Section("Menu shortcuts") {
                ForEach(DirectionShortcut.allCases) { command in
                    LabeledContent(command.title) {
                        ShortcutRecorder(preferences: preferences, command: command)
                    }
                }
            }
            Section("Keyboard layout") {
                Toggle("Switch keyboard layout with direction", isOn: $preferences.switchKeyboardWithDirection)
                Toggle("Switch direction with keyboard layout", isOn: $preferences.directionFollowsKeyboard)
                Text(
                    "Right to left selects your Hebrew (or other right-to-left) input source; left to right selects your last English-style one."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Toggle("Announce direction changes with VoiceOver", isOn: $preferences.announceDirectionChanges)
        }
        .formStyle(.grouped)
    }
}

/// Click, then press a shortcut. Escape cancels.
struct ShortcutRecorder: View {
    @ObservedObject var preferences: Preferences
    let command: DirectionShortcut
    @State private var isRecording = false
    @State private var monitor: Any?
    @State private var problem: String?

    var body: some View {
        HStack(spacing: 6) {
            if let problem {
                Text(problem).font(.caption).foregroundStyle(.red)
            }
            Button {
                isRecording ? stop() : start()
            } label: {
                Text(isRecording ? "Type shortcut…" : preferences.shortcut(for: command).description)
                    .frame(minWidth: 110)
            }
            .accessibilityLabel("\(command.title) shortcut: \(preferences.shortcut(for: command).description)")
            Button {
                preferences.resetShortcut(command)
                problem = nil
            } label: {
                Image(systemName: "arrow.counterclockwise")
            }
            .buttonStyle(.borderless)
            .help("Restore default (\(command.defaultSpec))")
            .accessibilityLabel("Restore default shortcut")
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        problem = nil
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {  // Escape
                stop()
                return nil
            }
            if let spec = Self.spec(from: event) {
                switch preferences.setShortcut(spec, for: command) {
                case .none: problem = nil
                case .needsModifier?: problem = "Add ⌘, ⌃, or ⌥"
                case .reservedBySystem?: problem = "\(spec) is used by macOS"
                case .duplicate?: problem = "\(spec) is already used"
                }
            }
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        isRecording = false
    }

    static func spec(from event: NSEvent) -> ShortcutSpec? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var modifiers: ShortcutSpec.Modifiers = []
        if flags.contains(.command) { modifiers.insert(.command) }
        if flags.contains(.control) { modifiers.insert(.control) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        let named: [UInt16: String] = [
            123: "left", 124: "right", 125: "down", 126: "up", 36: "return", 48: "tab", 49: "space", 51: "delete",
            115: "home", 119: "end", 116: "pageUp", 121: "pageDown",
            122: "f1", 120: "f2", 99: "f3", 118: "f4", 96: "f5", 97: "f6", 98: "f7", 100: "f8", 101: "f9", 109: "f10",
            103: "f11", 111: "f12",
        ]
        if let name = named[event.keyCode] { return ShortcutSpec(key: name, modifiers: modifiers) }
        // Use the key's character on an ASCII layout, so a Hebrew layout
        // still records ⌃⌘R rather than ⌃⌘ר.
        guard let characters = event.charactersIgnoringModifiers?.lowercased(), let first = characters.first else { return nil }
        let key = first.isASCII ? String(first) : (KeyCodeNames.ascii[event.keyCode] ?? String(first))
        return ShortcutSpec(key: key, modifiers: modifiers)
    }
}

/// US-layout characters for key codes, used when a non-Latin layout is active.
enum KeyCodeNames {
    static let ascii: [UInt16: String] = [
        0: "a", 11: "b", 8: "c", 2: "d", 14: "e", 3: "f", 5: "g", 4: "h", 34: "i", 38: "j", 40: "k", 37: "l", 46: "m",
        45: "n", 31: "o", 35: "p", 12: "q", 15: "r", 1: "s", 17: "t", 32: "u", 9: "v", 13: "w", 7: "x", 16: "y", 6: "z",
        29: "0", 18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9",
        33: "[", 30: "]", 41: ";", 39: "'", 43: ",", 47: ".", 44: "/", 42: "\\", 27: "-", 24: "=", 50: "`",
    ]
}
