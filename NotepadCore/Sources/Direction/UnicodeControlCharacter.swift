import Foundation

/// The invisible Unicode control characters that Windows offers under
/// "Insert Unicode control character", plus the isolates from Unicode 6.3.
public enum UnicodeControlCharacter: String, CaseIterable, Sendable, Identifiable {
    case leftToRightMark = "\u{200E}"
    case rightToLeftMark = "\u{200F}"
    case arabicLetterMark = "\u{061C}"
    case leftToRightEmbedding = "\u{202A}"
    case rightToLeftEmbedding = "\u{202B}"
    case popDirectionalFormatting = "\u{202C}"
    case leftToRightOverride = "\u{202D}"
    case rightToLeftOverride = "\u{202E}"
    case leftToRightIsolate = "\u{2066}"
    case rightToLeftIsolate = "\u{2067}"
    case firstStrongIsolate = "\u{2068}"
    case popDirectionalIsolate = "\u{2069}"
    case zeroWidthJoiner = "\u{200D}"
    case zeroWidthNonJoiner = "\u{200C}"

    public var id: String { abbreviation }

    /// The character as a string.
    public var character: String { rawValue }

    /// The Unicode scalar value.
    public var scalar: Unicode.Scalar { rawValue.unicodeScalars.first! }

    public var abbreviation: String {
        switch self {
        case .leftToRightMark: return "LRM"
        case .rightToLeftMark: return "RLM"
        case .arabicLetterMark: return "ALM"
        case .leftToRightEmbedding: return "LRE"
        case .rightToLeftEmbedding: return "RLE"
        case .popDirectionalFormatting: return "PDF"
        case .leftToRightOverride: return "LRO"
        case .rightToLeftOverride: return "RLO"
        case .leftToRightIsolate: return "LRI"
        case .rightToLeftIsolate: return "RLI"
        case .firstStrongIsolate: return "FSI"
        case .popDirectionalIsolate: return "PDI"
        case .zeroWidthJoiner: return "ZWJ"
        case .zeroWidthNonJoiner: return "ZWNJ"
        }
    }

    public var name: String {
        switch self {
        case .leftToRightMark: return "Left-to-right mark"
        case .rightToLeftMark: return "Right-to-left mark"
        case .arabicLetterMark: return "Arabic letter mark"
        case .leftToRightEmbedding: return "Left-to-right embedding"
        case .rightToLeftEmbedding: return "Right-to-left embedding"
        case .popDirectionalFormatting: return "Pop directional formatting"
        case .leftToRightOverride: return "Left-to-right override"
        case .rightToLeftOverride: return "Right-to-left override"
        case .leftToRightIsolate: return "Left-to-right isolate"
        case .rightToLeftIsolate: return "Right-to-left isolate"
        case .firstStrongIsolate: return "First strong isolate"
        case .popDirectionalIsolate: return "Pop directional isolate"
        case .zeroWidthJoiner: return "Zero width joiner"
        case .zeroWidthNonJoiner: return "Zero width non-joiner"
        }
    }

    /// Menu title, e.g. "LRM  Left-to-right mark (U+200E)".
    public var menuTitle: String {
        String(format: "%@ — %@ (U+%04X)", abbreviation, name, scalar.value)
    }

    /// Groups for menus, in the order Windows lists them.
    public static let marks: [UnicodeControlCharacter] = [.leftToRightMark, .rightToLeftMark, .arabicLetterMark]
    public static let embeddings: [UnicodeControlCharacter] = [
        .leftToRightEmbedding, .rightToLeftEmbedding, .leftToRightOverride, .rightToLeftOverride, .popDirectionalFormatting,
    ]
    public static let isolates: [UnicodeControlCharacter] = [
        .leftToRightIsolate, .rightToLeftIsolate, .firstStrongIsolate, .popDirectionalIsolate,
    ]
    public static let joiners: [UnicodeControlCharacter] = [.zeroWidthJoiner, .zeroWidthNonJoiner]

    /// The control character for a scalar, if it is one.
    public init?(scalar: Unicode.Scalar) {
        guard let match = Self.allCases.first(where: { $0.scalar == scalar }) else { return nil }
        self = match
    }

    // MARK: Showing control characters

    /// How "Show Unicode control characters" marks a character.
    public enum Marker: Sendable {
        /// Starts or marks left-to-right text: LRM, LRE, LRO, LRI.
        case leftToRight
        /// Starts or marks right-to-left text: RLM, ALM, RLE, RLO, RLI.
        case rightToLeft
        /// Ends an embedding, override, or isolate: PDF, PDI.
        case pop
        /// Takes its direction from the text: FSI.
        case firstStrong
        /// Joins or separates letters: ZWJ, ZWNJ.
        case joiner
    }

    public var marker: Marker {
        switch self {
        case .leftToRightMark, .leftToRightEmbedding, .leftToRightOverride, .leftToRightIsolate: return .leftToRight
        case .rightToLeftMark, .arabicLetterMark, .rightToLeftEmbedding, .rightToLeftOverride, .rightToLeftIsolate: return .rightToLeft
        case .popDirectionalFormatting, .popDirectionalIsolate: return .pop
        case .firstStrongIsolate: return .firstStrong
        case .zeroWidthJoiner, .zeroWidthNonJoiner: return .joiner
        }
    }

    /// Every control character, for fast scanning.
    public static let characterSet = CharacterSet(charactersIn: allCases.map(\.rawValue).joined())

    /// The control characters in `range` of `text`, with their UTF-16 offsets.
    public static func occurrences(in text: NSString, range: NSRange) -> [(offset: Int, character: UnicodeControlCharacter)] {
        var result: [(Int, UnicodeControlCharacter)] = []
        let end = min(NSMaxRange(range), text.length)
        var location = max(0, range.location)
        while location < end {
            let found = text.rangeOfCharacter(from: characterSet, options: [], range: NSRange(location: location, length: end - location))
            guard found.location != NSNotFound else { break }
            if let scalar = Unicode.Scalar(text.character(at: found.location)), let character = UnicodeControlCharacter(scalar: scalar) {
                result.append((found.location, character))
            }
            location = NSMaxRange(found)
        }
        return result
    }
}
