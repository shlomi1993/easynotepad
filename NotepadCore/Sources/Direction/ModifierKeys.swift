import Foundation

/// The physical modifier keys currently held, with left and right told apart.
public struct ModifierKeys: OptionSet, Hashable, Sendable, CustomStringConvertible {
    public let rawValue: UInt16
    public init(rawValue: UInt16) { self.rawValue = rawValue }

    public static let leftControl = ModifierKeys(rawValue: 1 << 0)
    public static let rightControl = ModifierKeys(rawValue: 1 << 1)
    public static let leftShift = ModifierKeys(rawValue: 1 << 2)
    public static let rightShift = ModifierKeys(rawValue: 1 << 3)
    public static let leftOption = ModifierKeys(rawValue: 1 << 4)
    public static let rightOption = ModifierKeys(rawValue: 1 << 5)
    public static let leftCommand = ModifierKeys(rawValue: 1 << 6)
    public static let rightCommand = ModifierKeys(rawValue: 1 << 7)
    public static let function = ModifierKeys(rawValue: 1 << 8)

    public static let controls: ModifierKeys = [.leftControl, .rightControl]
    public static let shifts: ModifierKeys = [.leftShift, .rightShift]
    /// Every modifier that is not part of a direction chord.
    public static let others: ModifierKeys = [.leftOption, .rightOption, .leftCommand, .rightCommand, .function]

    public var description: String {
        let names: [(ModifierKeys, String)] = [
            (.leftControl, "LCtrl"), (.rightControl, "RCtrl"),
            (.leftShift, "LShift"), (.rightShift, "RShift"),
            (.leftOption, "LOpt"), (.rightOption, "ROpt"),
            (.leftCommand, "LCmd"), (.rightCommand, "RCmd"),
            (.function, "Fn"),
        ]
        let held = names.filter { contains($0.0) }.map(\.1)
        return held.isEmpty ? "[]" : "[" + held.joined(separator: "+") + "]"
    }
}

// MARK: - Decoding macOS event flags

/// Device-dependent modifier masks from `IOKit/hidsystem/IOLLEvent.h`.
///
/// They live in the low 16 bits of `NSEvent.modifierFlags.rawValue` and
/// `CGEventFlags`. They are copied here so the core stays free of IOKit; a
/// hosted test checks them against the SDK header values.
public enum DeviceModifierMask {
    public static let leftControl: UInt64 = 0x0000_0001  // NX_DEVICELCTLKEYMASK
    public static let leftShift: UInt64 = 0x0000_0002  // NX_DEVICELSHIFTKEYMASK
    public static let rightShift: UInt64 = 0x0000_0004  // NX_DEVICERSHIFTKEYMASK
    public static let leftCommand: UInt64 = 0x0000_0008  // NX_DEVICELCMDKEYMASK
    public static let rightCommand: UInt64 = 0x0000_0010  // NX_DEVICERCMDKEYMASK
    public static let leftOption: UInt64 = 0x0000_0020  // NX_DEVICELALTKEYMASK
    public static let rightOption: UInt64 = 0x0000_0040  // NX_DEVICERALTKEYMASK
    public static let rightControl: UInt64 = 0x0000_2000  // NX_DEVICERCTLKEYMASK

    /// Device-independent masks (same values as `NSEvent.ModifierFlags`).
    public static let anyShift: UInt64 = 1 << 17
    public static let anyControl: UInt64 = 1 << 18
    public static let anyOption: UInt64 = 1 << 19
    public static let anyCommand: UInt64 = 1 << 20
    public static let function: UInt64 = 1 << 23

    static let allDeviceBits: UInt64 =
        leftControl | leftShift | rightShift | leftCommand | rightCommand | leftOption | rightOption | rightControl
}

/// Virtual key codes of modifier keys, as reported by `flagsChanged` events.
public enum ModifierKeyCode {
    public static let rightCommand: UInt16 = 54
    public static let leftCommand: UInt16 = 55
    public static let leftShift: UInt16 = 56
    public static let capsLock: UInt16 = 57
    public static let leftOption: UInt16 = 58
    public static let leftControl: UInt16 = 59
    public static let rightShift: UInt16 = 60
    public static let rightOption: UInt16 = 61
    public static let rightControl: UInt16 = 62
    public static let function: UInt16 = 63

    /// The modifier key a key code stands for, if any. Caps Lock is a lock
    /// state, not a held key, so it maps to nothing.
    public static func modifier(for keyCode: UInt16) -> ModifierKeys? {
        switch keyCode {
        case leftControl: return .leftControl
        case rightControl: return .rightControl
        case leftShift: return .leftShift
        case rightShift: return .rightShift
        case leftOption: return .leftOption
        case rightOption: return .rightOption
        case leftCommand: return .leftCommand
        case rightCommand: return .rightCommand
        case function: return .function
        default: return nil
        }
    }
}

extension ModifierKeys {
    /// Decodes the raw flags of a `flagsChanged` event.
    ///
    /// The device-dependent bits are authoritative. Some keyboards, virtual
    /// keyboards, and remappers deliver device-independent bits only; for those
    /// the caller passes the previously known state and the key code of the
    /// event, and the decoder tracks which side changed.
    ///
    /// - Parameters:
    ///   - rawFlags: `NSEvent.modifierFlags.rawValue` or `CGEventFlags.rawValue`.
    ///   - keyCode: The key code of the `flagsChanged` event, if known.
    ///   - previous: The state before this event, used by the fallback path.
    public static func decode(rawFlags: UInt64, keyCode: UInt16? = nil, previous: ModifierKeys = []) -> ModifierKeys {
        var keys: ModifierKeys = []
        typealias M = DeviceModifierMask
        if rawFlags & M.leftControl != 0 { keys.insert(.leftControl) }
        if rawFlags & M.rightControl != 0 { keys.insert(.rightControl) }
        if rawFlags & M.leftShift != 0 { keys.insert(.leftShift) }
        if rawFlags & M.rightShift != 0 { keys.insert(.rightShift) }
        if rawFlags & M.leftOption != 0 { keys.insert(.leftOption) }
        if rawFlags & M.rightOption != 0 { keys.insert(.rightOption) }
        if rawFlags & M.leftCommand != 0 { keys.insert(.leftCommand) }
        if rawFlags & M.rightCommand != 0 { keys.insert(.rightCommand) }
        if rawFlags & M.function != 0 { keys.insert(.function) }

        // Fallback for each family whose device-independent bit is set but
        // whose device bits are missing.
        func reconcile(any: UInt64, left: ModifierKeys, right: ModifierKeys) {
            let family: ModifierKeys = [left, right]
            let anyDown = rawFlags & any != 0
            if !anyDown {
                keys.subtract(family)
                return
            }
            guard keys.intersection(family).isEmpty else { return }
            var guess = previous.intersection(family)
            if let keyCode, let changed = ModifierKeyCode.modifier(for: keyCode), family.contains(changed) {
                // The family is still down after this event: the changed key
                // was pressed, or another key of the family is still held.
                if guess.contains(changed) {
                    guess.remove(changed)
                    if guess.isEmpty { guess.insert(changed) }
                } else {
                    guess.insert(changed)
                }
            }
            if guess.isEmpty { guess.insert(left) }
            keys.formUnion(guess)
        }
        reconcile(any: M.anyControl, left: .leftControl, right: .rightControl)
        reconcile(any: M.anyShift, left: .leftShift, right: .rightShift)
        reconcile(any: M.anyOption, left: .leftOption, right: .rightOption)
        reconcile(any: M.anyCommand, left: .leftCommand, right: .rightCommand)
        return keys
    }
}
