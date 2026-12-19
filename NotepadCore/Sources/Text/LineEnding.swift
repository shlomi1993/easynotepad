import Foundation

/// Line ending conventions, named as Notepad names them.
public enum LineEnding: String, Codable, CaseIterable, Sendable, Identifiable {
    case crlf
    case lf
    case cr

    public var id: String { rawValue }

    public var sequence: String {
        switch self {
        case .crlf: return "\r\n"
        case .lf: return "\n"
        case .cr: return "\r"
        }
    }

    /// Status bar label, e.g. "Windows (CRLF)".
    public var displayName: String {
        switch self {
        case .crlf: return "Windows (CRLF)"
        case .lf: return "Unix (LF)"
        case .cr: return "Macintosh (CR)"
        }
    }

    /// The result of scanning a text for line endings.
    public struct Detection: Equatable, Sendable {
        /// The first line ending in the text, or nil if it has none.
        public var first: LineEnding?
        public var crlfCount: Int
        public var lfCount: Int
        public var crCount: Int

        /// True if more than one kind occurs.
        public var isMixed: Bool {
            [crlfCount, lfCount, crCount].filter { $0 > 0 }.count > 1
        }
    }

    /// Scans `text` for line endings. Notepad saves a file with the *first*
    /// line ending it found, so that is what `first` reports.
    public static func detect(in text: String) -> Detection {
        var detection = Detection(first: nil, crlfCount: 0, lfCount: 0, crCount: 0)
        let units = text.utf8
        var iterator = units.makeIterator()
        var pendingCR = false
        func record(_ ending: LineEnding) {
            if detection.first == nil { detection.first = ending }
            switch ending {
            case .crlf: detection.crlfCount += 1
            case .lf: detection.lfCount += 1
            case .cr: detection.crCount += 1
            }
        }
        while let unit = iterator.next() {
            if pendingCR {
                pendingCR = false
                if unit == 0x0A {
                    record(.crlf)
                    continue
                }
                record(.cr)
            }
            if unit == 0x0D {
                pendingCR = true
            } else if unit == 0x0A {
                record(.lf)
            }
        }
        if pendingCR { record(.cr) }
        return detection
    }

    /// Converts every CRLF and CR in `text` to LF, the in-memory form.
    public static func normalizeToLF(_ text: String) -> String {
        guard text.utf8.contains(0x0D) else { return text }
        return text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }

    /// Converts LF-normalised text to this line ending.
    public func apply(to normalized: String) -> String {
        self == .lf ? normalized : normalized.replacingOccurrences(of: "\n", with: sequence)
    }
}
