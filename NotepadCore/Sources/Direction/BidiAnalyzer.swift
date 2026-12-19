import Foundation

/// The strong bidirectional character types of UAX #9.
public enum StrongBidiClass: Equatable, Sendable {
    case leftToRight  // L
    case rightToLeft  // R
    case arabicLetter  // AL

    public var direction: WritingDirection {
        self == .leftToRight ? .leftToRight : .rightToLeft
    }
}

/// Paragraph-level bidi analysis: the parts of UAX #9 an editor needs to pick
/// a paragraph's base direction.
public enum BidiAnalyzer {
    /// The strong class of a scalar, or nil for weak and neutral characters
    /// (digits, punctuation, spaces, marks, controls).
    ///
    /// Foundation does not expose the Unicode Bidi_Class property, so this
    /// classifies by block: R for Hebrew and the other right-to-left scripts,
    /// AL for Arabic-script blocks (excluding their digits and marks), and L for
    /// any other letter. This matches Bidi_Class for every assigned letter in
    /// those blocks; the corpus tests cover the cases an editor meets.
    public static func strongClass(of scalar: Unicode.Scalar) -> StrongBidiClass? {
        let v = scalar.value
        switch v {
        case 0x200E: return .leftToRight  // LRM
        case 0x200F: return .rightToLeft  // RLM
        case 0x061C: return .arabicLetter  // ALM
        default: break
        }
        let props = scalar.properties
        // Marks, digits, punctuation, and symbols are never strong here.
        switch props.generalCategory {
        case .nonspacingMark, .enclosingMark, .decimalNumber, .format, .control,
            .spaceSeparator, .lineSeparator, .paragraphSeparator:
            return nil
        default: break
        }
        if isRightToLeftBlock(v) {
            if isArabicBlock(v) {
                // Arabic-Indic digits are AN, extended digits are EN.
                if (0x0660...0x0669).contains(v) || (0x06F0...0x06F9).contains(v) { return nil }
                return props.isAlphabetic || [0x061B, 0x061E, 0x061F, 0x06D4].contains(v) ? .arabicLetter : nil
            }
            return props.isAlphabetic || isHebrewPunctuation(v) ? .rightToLeft : nil
        }
        if props.isAlphabetic {
            return .leftToRight
        }
        return nil
    }

    /// UAX #9 rules P2 and P3: the direction of the first strong character,
    /// skipping text between an isolate initiator and its matching PDI.
    /// Returns nil when the text has no strong character.
    public static func firstStrongDirection<S: StringProtocol>(_ text: S) -> WritingDirection? {
        var isolateDepth = 0
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x2066, 0x2067, 0x2068:  // LRI, RLI, FSI
                isolateDepth += 1
                continue
            case 0x2069:  // PDI
                if isolateDepth > 0 { isolateDepth -= 1 }
                continue
            case 0x000A, 0x000D, 0x2029:
                // A paragraph separator ends the paragraph.
                return nil
            default:
                break
            }
            if isolateDepth == 0, let strong = strongClass(of: scalar) {
                return strong.direction
            }
        }
        return nil
    }

    /// The direction to use for a paragraph in auto mode: its first strong
    /// character, or `fallback` when it has none.
    public static func resolvedDirection<S: StringProtocol>(of paragraph: S, fallback: WritingDirection) -> WritingDirection {
        firstStrongDirection(paragraph) ?? fallback
    }

    /// True if the text contains any right-to-left strong character.
    public static func containsRightToLeft<S: StringProtocol>(_ text: S) -> Bool {
        text.unicodeScalars.contains { strongClass(of: $0)?.direction == .rightToLeft }
    }

    /// The UTF-16 ranges of the paragraphs of `text`, each including its
    /// terminator. An empty text has one empty paragraph. A trailing newline
    /// produces a final empty paragraph, as in `NSTextView`.
    public static func paragraphRanges(in text: NSString) -> [NSRange] {
        var ranges: [NSRange] = []
        let length = text.length
        var start = 0
        while start < length {
            var end = 0
            var contentsEnd = 0
            text.getParagraphStart(nil, end: &end, contentsEnd: &contentsEnd, for: NSRange(location: start, length: 0))
            ranges.append(NSRange(location: start, length: end - start))
            start = end
        }
        if length == 0 || isParagraphSeparator(text.character(at: length - 1)) {
            ranges.append(NSRange(location: length, length: 0))
        }
        return ranges
    }

    private static func isParagraphSeparator(_ unit: unichar) -> Bool {
        unit == 0x0A || unit == 0x0D || unit == 0x2029 || unit == 0x85
    }

    private static func isRightToLeftBlock(_ v: UInt32) -> Bool {
        switch v {
        case 0x0590...0x08FF,  // Hebrew, Arabic, Syriac, Thaana, NKo, Samaritan, Mandaic, Arabic Ext.
            0xFB1D...0xFDFF,  // Hebrew and Arabic presentation forms A
            0xFE70...0xFEFF,  // Arabic presentation forms B
            0x10800...0x10FFF,  // Historic RTL scripts
            0x1E800...0x1EFFF:  // Mende Kikakui, Adlam, Arabic math
            return true
        default:
            return false
        }
    }

    private static func isArabicBlock(_ v: UInt32) -> Bool {
        switch v {
        case 0x0600...0x074F, 0x0750...0x077F, 0x0870...0x08FF, 0xFB50...0xFDFF, 0xFE70...0xFEFF, 0x1EE00...0x1EEFF:
            return true
        default:
            return false
        }
    }

    private static func isHebrewPunctuation(_ v: UInt32) -> Bool {
        // Maqaf, paseq, sof pasuq, nun hafukha, geresh, gershayim: Bidi_Class R.
        [0x05BE, 0x05C0, 0x05C3, 0x05C6, 0x05F3, 0x05F4].contains(v)
    }
}
