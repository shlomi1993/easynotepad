import Foundation

/// Converts between a character and its hexadecimal code, like Alt+X in
/// Word and WordPad: "5d0" becomes "א", and "א" becomes "05D0".
public enum UnicodeConversion {
    /// The edit to make: replace `range` with `replacement`.
    public struct Edit: Equatable, Sendable {
        public var range: NSRange
        public var replacement: String
    }

    /// The conversion for the current selection, or nil if there is nothing
    /// to convert.
    ///
    /// - A selection that is a hexadecimal code (optionally "U+…") becomes
    ///   that character; a selection of one character becomes its code.
    /// - With no selection, up to six hexadecimal digits before the caret
    ///   (optionally after "U+") become a character. Otherwise the character
    ///   before the caret becomes its code.
    public static func edit(in text: NSString, selection: NSRange) -> Edit? {
        guard selection.location != NSNotFound, NSMaxRange(selection) <= text.length else { return nil }
        if selection.length > 0 {
            let selected = text.substring(with: selection)
            if let character = character(forCode: selected) {
                return Edit(range: selection, replacement: character)
            }
            if selected.unicodeScalars.count == 1, let scalar = selected.unicodeScalars.first {
                return Edit(range: selection, replacement: code(for: scalar))
            }
            return nil
        }
        let caret = selection.location
        // Hex digits before the caret, at most six.
        var start = caret
        while start > 0, caret - start < 6, isHexDigit(text.character(at: start - 1)) { start -= 1 }
        if start < caret {
            var range = NSRange(location: start, length: caret - start)
            if start >= 2, text.substring(with: NSRange(location: start - 2, length: 2)).uppercased() == "U+" {
                range = NSRange(location: start - 2, length: caret - start + 2)
            }
            if let character = character(forCode: text.substring(with: range)) {
                return Edit(range: range, replacement: character)
            }
        }
        // The scalar before the caret becomes its code.
        guard caret > 0 else { return nil }
        let unit = text.character(at: caret - 1)
        if UTF16.isTrailSurrogate(unit), caret >= 2 {
            let lead = text.character(at: caret - 2)
            guard UTF16.isLeadSurrogate(lead),
                let scalar = Unicode.Scalar(0x10000 + (UInt32(lead) - 0xD800) << 10 + (UInt32(unit) - 0xDC00))
            else { return nil }
            return Edit(range: NSRange(location: caret - 2, length: 2), replacement: code(for: scalar))
        }
        guard let scalar = Unicode.Scalar(unit) else { return nil }
        return Edit(range: NSRange(location: caret - 1, length: 1), replacement: code(for: scalar))
    }

    /// "05D0" for א: uppercase, at least four digits, no prefix.
    public static func code(for scalar: Unicode.Scalar) -> String {
        let hex = String(scalar.value, radix: 16, uppercase: true)
        return String(repeating: "0", count: max(0, 4 - hex.count)) + hex
    }

    /// The character for "5D0", "05d0" or "U+05D0"; nil if it is not a valid,
    /// non-control code point.
    public static func character(forCode code: String) -> String? {
        var digits = Substring(code)
        if digits.uppercased().hasPrefix("U+") { digits = digits.dropFirst(2) }
        guard (1...6).contains(digits.count), digits.allSatisfy(\.isHexDigit), let value = UInt32(digits, radix: 16),
            let scalar = Unicode.Scalar(value), value >= 0x20, !(0x7F...0x9F).contains(value)
        else { return nil }
        return String(Character(scalar))
    }

    private static func isHexDigit(_ unit: unichar) -> Bool {
        (0x30...0x39).contains(unit) || (0x41...0x46).contains(unit) || (0x61...0x66).contains(unit)
    }
}
