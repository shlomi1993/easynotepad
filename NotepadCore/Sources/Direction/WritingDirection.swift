import Foundation

/// The base writing direction of a document or paragraph.
public enum WritingDirection: String, Codable, CaseIterable, Sendable {
    case leftToRight
    case rightToLeft

    /// The other direction.
    public var toggled: WritingDirection {
        self == .leftToRight ? .rightToLeft : .leftToRight
    }

    /// Short label for the status bar ("LTR" or "RTL").
    public var shortLabel: String {
        self == .leftToRight ? "LTR" : "RTL"
    }

    /// Spoken and menu label.
    public var displayName: String {
        self == .leftToRight ? "Left to Right" : "Right to Left"
    }
}

/// How direction is applied to the paragraphs of a document.
public enum DirectionMode: String, Codable, CaseIterable, Sendable {
    /// Every paragraph uses the document direction, like Windows Notepad's
    /// "Right-to-left reading order".
    case document
    /// Each paragraph is resolved by its first strong character (UAX #9 P2/P3);
    /// paragraphs without a strong character use the document direction.
    case autoPerParagraph
}

/// A command emitted by any direction control (chord, menu, button).
public enum DirectionCommand: Equatable, Sendable {
    case set(WritingDirection)
    case toggle

    /// The direction that results from applying this command to `current`.
    public func apply(to current: WritingDirection) -> WritingDirection {
        switch self {
        case .set(let direction): return direction
        case .toggle: return current.toggled
        }
    }
}
