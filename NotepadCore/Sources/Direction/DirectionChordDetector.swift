import Foundation

/// How Control+Shift chords map to directions.
public enum ChordMatching: String, Codable, CaseIterable, Sendable {
    /// The Windows rule: the side of the Shift key decides, with either
    /// Control key. Ctrl+Left Shift → LTR, Ctrl+Right Shift → RTL. This is the
    /// only mode that works on keyboards without a Right Control key, such as
    /// the built-in MacBook keyboard.
    case windowsCompatible
    /// Both keys must be on the same side: Left Ctrl+Left Shift → LTR and
    /// Right Ctrl+Right Shift → RTL. Wrong-side pairs are ignored.
    case sameSideOnly
}

/// An input to the chord detector.
public enum ChordInput: Equatable, Sendable {
    /// The set of physical modifier keys held changed.
    case modifiersChanged(ModifierKeys, at: TimeInterval)
    /// A non-modifier key went down (including auto-repeat).
    case keyDown(at: TimeInterval)
    /// A mouse or trackpad button went down.
    case pointerDown
    /// Focus moved away (window or app deactivated); forget everything.
    case reset
}

/// A pure state machine that turns modifier events into direction commands,
/// mimicking the Windows Ctrl+Left Shift / Ctrl+Right Shift chords.
///
/// The chord fires when it is *released*, only if nothing else happened while
/// it was held, and only if it was held briefly. See `docs/design.md` §3.2.
public struct DirectionChordDetector: Sendable {
    public struct Configuration: Equatable, Sendable {
        public var matching: ChordMatching
        /// The chord must be released within this many seconds of arming.
        public var maxHold: TimeInterval
        /// Minimum time between two fires.
        public var debounce: TimeInterval
        /// Treat Right Option as Right Control. Mac keyboards, including every
        /// MacBook, have Right Option where PC keyboards have Right Control, so
        /// this makes the Windows hand position work.
        public var rightOptionIsControl: Bool

        public init(
            matching: ChordMatching = .windowsCompatible, maxHold: TimeInterval = 1.5, debounce: TimeInterval = 0.12,
            rightOptionIsControl: Bool = true
        ) {
            self.matching = matching
            self.maxHold = maxHold
            self.debounce = debounce
            self.rightOptionIsControl = rightOptionIsControl
        }
    }

    public enum State: Equatable, Sendable {
        /// No chord in progress.
        case idle
        /// A valid chord is held; it fires on release.
        case armed(WritingDirection, since: TimeInterval)
        /// The chord fired or was cancelled; wait until Control and Shift are
        /// both released (or one is released and pressed again).
        case spent
    }

    public var configuration: Configuration
    public private(set) var state: State = .idle
    public private(set) var held: ModifierKeys = []
    private var lastFire: TimeInterval = -.infinity

    public init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
    }

    /// Feeds one input. Returns a direction when the chord fires.
    public mutating func handle(_ input: ChordInput) -> WritingDirection? {
        switch input {
        case .reset:
            state = .idle
            held = []
            return nil

        case .pointerDown, .keyDown:
            if case .armed = state { state = .spent }
            return nil

        case .modifiersChanged(let keys, let time):
            let previous = held
            held = keys
            return modifiersChanged(from: chordKeys(previous), to: chordKeys(keys), at: time)
        }
    }

    /// The keys as the chord logic sees them: Right Option counts as Right
    /// Control when that option is on. `held` keeps the physical keys.
    private func chordKeys(_ keys: ModifierKeys) -> ModifierKeys {
        // With Right Control also held, Right Option stays an extra key and
        // cancels the chord.
        guard configuration.rightOptionIsControl, keys.contains(.rightOption), !keys.contains(.rightControl) else { return keys }
        var mapped = keys
        mapped.remove(.rightOption)
        mapped.insert(.rightControl)
        return mapped
    }

    /// The direction a set of held modifiers would arm, or nil if it is not a
    /// valid chord under the current matching mode.
    public func chordDirection(for keys: ModifierKeys) -> WritingDirection? {
        let keys = chordKeys(keys)
        guard keys.intersection(.others).isEmpty else { return nil }
        let controls = keys.intersection(.controls)
        let shifts = keys.intersection(.shifts)
        // Exactly one Control and exactly one Shift.
        guard controls == .leftControl || controls == .rightControl else { return nil }
        guard shifts == .leftShift || shifts == .rightShift else { return nil }
        switch configuration.matching {
        case .windowsCompatible:
            return shifts == .leftShift ? .leftToRight : .rightToLeft
        case .sameSideOnly:
            if controls == .leftControl && shifts == .leftShift { return .leftToRight }
            if controls == .rightControl && shifts == .rightShift { return .rightToLeft }
            return nil
        }
    }

    private mutating func modifiersChanged(from previous: ModifierKeys, to keys: ModifierKeys, at time: TimeInterval) -> WritingDirection? {
        let added = keys.subtracting(previous)
        let removed = previous.subtracting(keys)
        let chordKeys = ModifierKeys.controls.union(.shifts)

        switch state {
        case .idle:
            if let direction = chordDirection(for: keys) {
                state = .armed(direction, since: time)
            } else if !keys.intersection(chordKeys).isEmpty, !keys.intersection(.others).isEmpty {
                // Ctrl or Shift is part of some other shortcut in progress.
                state = .spent
            } else if keys.isSuperset(of: .controls) || keys.isSuperset(of: .shifts) {
                state = .spent
            }
            return nil

        case .armed(let direction, let since):
            if !added.isEmpty {
                // Anything joining a held chord (Option, Command, Fn, the other
                // Shift or Control) cancels it.
                state = .spent
                return nil
            }
            guard !removed.intersection(chordKeys).isEmpty else {
                return nil
            }
            // The chord was released: decide whether to fire.
            state = keys.intersection(chordKeys).isEmpty ? .idle : .spent
            let heldFor = time - since
            guard heldFor >= 0, heldFor <= configuration.maxHold else { return nil }
            guard time - lastFire >= configuration.debounce else { return nil }
            lastFire = time
            return direction

        case .spent:
            if keys.intersection(chordKeys).isEmpty, keys.intersection(.others).isEmpty {
                state = .idle
            } else if !added.isEmpty, chordKeys.contains(added), let direction = chordDirection(for: keys),
                !removedOthersOnly(removed)
            {
                // One chord key was released and pressed again while the other
                // stayed down: a deliberate second press re-arms.
                state = .armed(direction, since: time)
            } else if keys.intersection(chordKeys).isEmpty {
                // Only other modifiers remain; wait for them too.
                state = .spent
            }
            return nil
        }
    }

    private func removedOthersOnly(_ removed: ModifierKeys) -> Bool {
        !removed.isEmpty && removed.isSubset(of: .others)
    }
}
