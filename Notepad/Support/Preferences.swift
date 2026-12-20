import AppKit
import Combine
import NotepadCore
import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: return "Use system setting"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
    var appearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

/// What happens when the app starts, as in Notepad's "When Notepad starts".
enum StartupBehavior: String, CaseIterable, Identifiable {
    case continueSession, newSession
    var id: String { rawValue }
    var title: String {
        switch self {
        case .continueSession: return "Continue previous session"
        case .newSession: return "Start new session and discard unsaved changes"
        }
    }
}

/// Where files opened from Finder go, as in Notepad's "Opening files".
enum OpenFilesIn: String, CaseIterable, Identifiable {
    case newTab, newWindow
    var id: String { rawValue }
    var title: String { self == .newTab ? "Open in a new tab" : "Open in a new window" }
}

/// The rebindable direction commands.
enum DirectionShortcut: String, CaseIterable, Identifiable, Codable {
    case leftToRight, rightToLeft, toggle
    var id: String { rawValue }
    var title: String {
        switch self {
        case .leftToRight: return "Left to Right"
        case .rightToLeft: return "Right to Left"
        case .toggle: return "Toggle Direction"
        }
    }
    var defaultSpec: ShortcutSpec {
        switch self {
        case .leftToRight: return .defaultLeftToRight
        case .rightToLeft: return .defaultRightToLeft
        case .toggle: return .defaultToggleDirection
        }
    }
}

/// User settings, persisted in `UserDefaults`.
final class Preferences: ObservableObject {
    static let shared = Preferences(defaults: Preferences.makeDefaults())

    let defaults: UserDefaults

    @Published var theme: AppTheme { didSet { set(theme.rawValue, "theme") } }
    @Published var fontName: String? { didSet { set(fontName, "fontName") } }
    /// Page Setup header and footer, with Notepad's codes (see PageTemplate).
    @Published var printHeader: String { didSet { set(printHeader, "printHeader") } }
    @Published var printFooter: String { didSet { set(printFooter, "printFooter") } }
    @Published var fontSize: Double { didSet { set(fontSize, "fontSize") } }
    @Published var wordWrap: Bool { didSet { set(wordWrap, "wordWrap") } }
    @Published var showStatusBar: Bool { didSet { set(showStatusBar, "showStatusBar") } }
    @Published var showControlCharacters: Bool { didSet { set(showControlCharacters, "showControlCharacters") } }
    @Published var showToolbar: Bool { didSet { set(showToolbar, "showToolbar") } }
    @Published var spellCheck: Bool { didSet { set(spellCheck, "spellCheck") } }
    @Published var autocorrect: Bool { didSet { set(autocorrect, "autocorrect") } }
    @Published var startup: StartupBehavior { didSet { set(startup.rawValue, "startup") } }
    @Published var openFilesIn: OpenFilesIn { didSet { set(openFilesIn.rawValue, "openFilesIn") } }
    @Published var defaultEncoding: TextEncoding { didSet { set(defaultEncoding.rawValue, "defaultEncoding") } }
    @Published var defaultLineEnding: LineEnding { didSet { set(defaultLineEnding.rawValue, "defaultLineEnding") } }
    @Published var defaultDirection: WritingDirection { didSet { set(defaultDirection.rawValue, "defaultDirection") } }
    @Published var directionMode: DirectionMode { didSet { set(directionMode.rawValue, "directionMode") } }
    @Published var chordsEnabled: Bool { didSet { set(chordsEnabled, "chordsEnabled") } }
    @Published var chordMatching: ChordMatching { didSet { set(chordMatching.rawValue, "chordMatching") } }
    /// Right Option counts as Right Control in the chords (Mac keyboards have
    /// Right Option where PC keyboards have Right Control).
    @Published var rightOptionAsControl: Bool { didSet { set(rightOptionAsControl, "rightOptionAsControl") } }
    @Published var switchKeyboardWithDirection: Bool { didSet { set(switchKeyboardWithDirection, "switchKeyboardWithDirection") } }
    @Published var directionFollowsKeyboard: Bool { didSet { set(directionFollowsKeyboard, "directionFollowsKeyboard") } }
    @Published var announceDirectionChanges: Bool { didSet { set(announceDirectionChanges, "announceDirectionChanges") } }
    @Published var searchOptions: SearchOptions { didSet { setCodable(searchOptions, "searchOptions") } }
    @Published private(set) var shortcuts: [DirectionShortcut: ShortcutSpec] { didSet { setCodable(shortcuts, "shortcuts") } }

    init(defaults: UserDefaults) {
        self.defaults = defaults
        func string(_ key: String) -> String? { defaults.string(forKey: "np." + key) }
        func bool(_ key: String, _ fallback: Bool) -> Bool {
            defaults.object(forKey: "np." + key) == nil ? fallback : defaults.bool(forKey: "np." + key)
        }
        theme = string("theme").flatMap(AppTheme.init) ?? .system
        fontName = string("fontName")
        printHeader = string("printHeader") ?? PageTemplate.defaultHeader
        printFooter = string("printFooter") ?? PageTemplate.defaultFooter
        fontSize = defaults.object(forKey: "np.fontSize") == nil ? 13 : max(6, defaults.double(forKey: "np.fontSize"))
        wordWrap = bool("wordWrap", true)
        showStatusBar = bool("showStatusBar", true)
        showControlCharacters = bool("showControlCharacters", false)
        showToolbar = bool("showToolbar", true)
        spellCheck = bool("spellCheck", true)
        autocorrect = bool("autocorrect", false)
        startup = string("startup").flatMap(StartupBehavior.init) ?? .continueSession
        openFilesIn = string("openFilesIn").flatMap(OpenFilesIn.init) ?? .newTab
        defaultEncoding = string("defaultEncoding").flatMap(TextEncoding.init) ?? .utf8
        defaultLineEnding = string("defaultLineEnding").flatMap(LineEnding.init) ?? .lf
        defaultDirection = string("defaultDirection").flatMap(WritingDirection.init) ?? .leftToRight
        directionMode = string("directionMode").flatMap(DirectionMode.init) ?? .document
        chordsEnabled = bool("chordsEnabled", true)
        chordMatching = string("chordMatching").flatMap(ChordMatching.init) ?? .windowsCompatible
        rightOptionAsControl = bool("rightOptionAsControl", true)
        switchKeyboardWithDirection = bool("switchKeyboardWithDirection", false)
        directionFollowsKeyboard = bool("directionFollowsKeyboard", false)
        announceDirectionChanges = bool("announceDirectionChanges", true)
        searchOptions = Self.decode(SearchOptions.self, defaults.data(forKey: "np.searchOptions")) ?? SearchOptions()
        shortcuts = Self.decode([DirectionShortcut: ShortcutSpec].self, defaults.data(forKey: "np.shortcuts")) ?? [:]
    }

    // MARK: Shortcuts

    func shortcut(for command: DirectionShortcut) -> ShortcutSpec {
        shortcuts[command] ?? command.defaultSpec
    }

    /// Binds a shortcut, or returns why it can't be used.
    @discardableResult
    func setShortcut(_ spec: ShortcutSpec, for command: DirectionShortcut) -> ShortcutSpec.ValidationProblem? {
        let others = DirectionShortcut.allCases.filter { $0 != command }.map { shortcut(for: $0) }
        if let problem = spec.validate(against: others) { return problem }
        shortcuts[command] = spec
        return nil
    }

    func resetShortcut(_ command: DirectionShortcut) {
        shortcuts[command] = nil
    }

    // MARK: Fonts

    /// The editor font at 100% zoom.
    var editorFont: NSFont {
        EditorFont.font(name: fontName, size: CGFloat(fontSize))
    }

    var fontDisplayName: String {
        let font = editorFont
        return "\(font.displayName ?? font.fontName) \(Int(font.pointSize)) pt"
    }

    // MARK: Storage

    private func set(_ value: Any?, _ key: String) {
        if let value { defaults.set(value, forKey: "np." + key) } else { defaults.removeObject(forKey: "np." + key) }
    }

    private func setCodable<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: "np." + key)
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ data: Data?) -> T? {
        data.flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    /// UI tests run against a fresh, private defaults domain.
    static func makeDefaults() -> UserDefaults {
        if LaunchOptions.isUITesting, let suite = UserDefaults(suiteName: "io.github.shlomi1993.Notepad.uitests") {
            suite.removePersistentDomain(forName: "io.github.shlomi1993.Notepad.uitests")
            // Arguments such as `-np.chordsEnabled NO` still win through the
            // argument domain of the standard defaults.
            for (key, value) in UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain) where key.hasPrefix("np.") {
                suite.set(value, forKey: key)
            }
            return suite
        }
        return .standard
    }
}

extension ShortcutSpec {
    /// The SwiftUI shortcut for menu items.
    var keyboardShortcut: KeyboardShortcut? {
        let equivalent: KeyEquivalent
        switch key {
        case "left": equivalent = .leftArrow
        case "right": equivalent = .rightArrow
        case "up": equivalent = .upArrow
        case "down": equivalent = .downArrow
        case "return": equivalent = .return
        case "tab": equivalent = .tab
        case "space": equivalent = .space
        case "delete": equivalent = .delete
        case "escape": equivalent = .escape
        case "home": equivalent = .home
        case "end": equivalent = .end
        case "pageUp": equivalent = .pageUp
        case "pageDown": equivalent = .pageDown
        default:
            if key.count == 1, let character = key.first {
                equivalent = KeyEquivalent(character)
            } else if key.hasPrefix("f"), let number = Int(key.dropFirst()), (1...20).contains(number),
                let scalar = Unicode.Scalar(0xF703 + number)
            {
                equivalent = KeyEquivalent(Character(scalar))
            } else {
                return nil
            }
        }
        var eventModifiers: EventModifiers = []
        if modifiers.contains(.command) { eventModifiers.insert(.command) }
        if modifiers.contains(.control) { eventModifiers.insert(.control) }
        if modifiers.contains(.option) { eventModifiers.insert(.option) }
        if modifiers.contains(.shift) { eventModifiers.insert(.shift) }
        return KeyboardShortcut(equivalent, modifiers: eventModifiers)
    }
}
