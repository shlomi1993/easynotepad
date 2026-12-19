import Foundation

/// A rebindable keyboard shortcut, stored in preferences.
public struct ShortcutSpec: Codable, Hashable, Sendable, CustomStringConvertible {
    public struct Modifiers: OptionSet, Codable, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let control = Modifiers(rawValue: 1 << 0)
        public static let option = Modifiers(rawValue: 1 << 1)
        public static let shift = Modifiers(rawValue: 1 << 2)
        public static let command = Modifiers(rawValue: 1 << 3)
    }

    /// The key: a single lowercase character, or a named key such as "left".
    public var key: String
    public var modifiers: Modifiers

    public init(key: String, modifiers: Modifiers) {
        self.key = key.count == 1 ? key.lowercased() : key
        self.modifiers = modifiers
    }

    /// Named non-character keys and their glyphs.
    public static let namedKeys: [String: String] = [
        "left": "←", "right": "→", "up": "↑", "down": "↓",
        "return": "↩", "tab": "⇥", "space": "Space", "delete": "⌫", "escape": "⎋",
        "home": "↖", "end": "↘", "pageUp": "⇞", "pageDown": "⇟",
        "f1": "F1", "f2": "F2", "f3": "F3", "f4": "F4", "f5": "F5", "f6": "F6",
        "f7": "F7", "f8": "F8", "f9": "F9", "f10": "F10", "f11": "F11", "f12": "F12",
    ]

    /// Menu-style rendering, e.g. "⌃⌘L".
    public var description: String {
        var text = ""
        if modifiers.contains(.control) { text += "⌃" }
        if modifiers.contains(.option) { text += "⌥" }
        if modifiers.contains(.shift) { text += "⇧" }
        if modifiers.contains(.command) { text += "⌘" }
        text += Self.namedKeys[key] ?? key.uppercased()
        return text
    }

    // MARK: Defaults

    public static let defaultLeftToRight = ShortcutSpec(key: "l", modifiers: [.control, .command])
    public static let defaultRightToLeft = ShortcutSpec(key: "r", modifiers: [.control, .command])
    public static let defaultToggleDirection = ShortcutSpec(key: "t", modifiers: [.control, .command])

    // MARK: Validation

    /// Shortcuts macOS or every Mac app reserves, which a direction command
    /// must not take over.
    public static let reserved: Set<ShortcutSpec> = {
        let cmd: Modifiers = [.command]
        var set: Set<ShortcutSpec> = []
        for key in [
            "q", "w", "n", "o", "s", "p", "z", "x", "c", "v", "a", "f", "g", "h", "m", ",", "t", "l", "0", "=", "-", "`", "tab", "space",
        ] {
            set.insert(ShortcutSpec(key: key, modifiers: cmd))
        }
        set.insert(ShortcutSpec(key: "z", modifiers: [.command, .shift]))
        set.insert(ShortcutSpec(key: "s", modifiers: [.command, .shift]))
        set.insert(ShortcutSpec(key: "g", modifiers: [.command, .shift]))
        set.insert(ShortcutSpec(key: "n", modifiers: [.command, .shift]))
        set.insert(ShortcutSpec(key: "w", modifiers: [.command, .shift]))
        set.insert(ShortcutSpec(key: "3", modifiers: [.command, .shift]))
        set.insert(ShortcutSpec(key: "4", modifiers: [.command, .shift]))
        set.insert(ShortcutSpec(key: "5", modifiers: [.command, .shift]))
        set.insert(ShortcutSpec(key: "h", modifiers: [.command, .option]))
        set.insert(ShortcutSpec(key: "m", modifiers: [.command, .option]))
        set.insert(ShortcutSpec(key: "f", modifiers: [.command, .option]))
        set.insert(ShortcutSpec(key: "s", modifiers: [.command, .option]))
        set.insert(ShortcutSpec(key: "escape", modifiers: [.command, .option]))
        set.insert(ShortcutSpec(key: "d", modifiers: [.command, .option]))
        set.insert(ShortcutSpec(key: "f", modifiers: [.command, .control]))  // Full screen
        set.insert(ShortcutSpec(key: "q", modifiers: [.command, .control]))  // Lock screen
        set.insert(ShortcutSpec(key: "d", modifiers: [.command, .control]))  // Look up
        set.insert(ShortcutSpec(key: "space", modifiers: [.command, .control]))  // Emoji & symbols
        set.insert(ShortcutSpec(key: "space", modifiers: [.control]))  // Input source
        set.insert(ShortcutSpec(key: "space", modifiers: [.control, .option]))
        for arrow in ["left", "right", "up", "down"] {
            set.insert(ShortcutSpec(key: arrow, modifiers: [.control]))  // Mission Control
            set.insert(ShortcutSpec(key: arrow, modifiers: [.command]))  // Text navigation
            set.insert(ShortcutSpec(key: arrow, modifiers: [.option]))
            set.insert(ShortcutSpec(key: arrow, modifiers: [.command, .shift]))
            set.insert(ShortcutSpec(key: arrow, modifiers: [.option, .shift]))
        }
        return set
    }()

    public enum ValidationProblem: Equatable, Sendable {
        case needsModifier
        case reservedBySystem
        case duplicate
    }

    /// Checks a candidate shortcut. `others` are the other bindable shortcuts,
    /// which must not repeat.
    public func validate(against others: [ShortcutSpec]) -> ValidationProblem? {
        let isFunctionKey = key.hasPrefix("f") && key.count > 1 && Int(key.dropFirst()) != nil
        if modifiers.subtracting(.shift).isEmpty && !isFunctionKey { return .needsModifier }
        if Self.reserved.contains(self) { return .reservedBySystem }
        if others.contains(self) { return .duplicate }
        return nil
    }
}
