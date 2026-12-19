import Foundation

/// Guesses the encoding of file bytes, in the order described in
/// `docs/design.md` §5: BOM, BOM-less UTF-16, strict UTF-8, Hebrew single-byte
/// code pages, then ANSI.
public enum EncodingDetector {
    /// How many leading bytes the UTF-16 heuristic looks at.
    static let sampleSize = 4096

    public static func detect(_ data: Data) -> TextEncoding {
        if data.isEmpty { return .utf8 }
        if let bom = detectBOM(data) { return bom }
        if let utf16 = detectBOMlessUTF16(data) { return utf16 }
        if isValidUTF8(data) { return .utf8 }
        if looksHebrew(data) {
            return looksLikeISO8859_8(data) ? .iso8859_8 : .windows1255
        }
        return .ansi
    }

    /// The encoding announced by a byte order mark, if the data starts with one.
    public static func detectBOM(_ data: Data) -> TextEncoding? {
        let prefix = [UInt8](data.prefix(3))
        if prefix.count >= 3, prefix[0] == 0xEF, prefix[1] == 0xBB, prefix[2] == 0xBF { return .utf8WithBOM }
        if prefix.count >= 2, prefix[0] == 0xFF, prefix[1] == 0xFE { return .utf16LittleEndian }
        if prefix.count >= 2, prefix[0] == 0xFE, prefix[1] == 0xFF { return .utf16BigEndian }
        return nil
    }

    /// UTF-16 without a BOM shows up as NUL bytes in every other position for
    /// mostly-Latin text. Requires an even length and a strong majority.
    static func detectBOMlessUTF16(_ data: Data) -> TextEncoding? {
        let sample = [UInt8](data.prefix(sampleSize))
        guard sample.count >= 4, sample.count % 2 == 0 else { return nil }
        var evenNulls = 0
        var oddNulls = 0
        for (index, byte) in sample.enumerated() where byte == 0 {
            if index % 2 == 0 { evenNulls += 1 } else { oddNulls += 1 }
        }
        let pairs = sample.count / 2
        // Little endian ASCII: "A\0" → NULs at odd offsets.
        if oddNulls * 10 >= pairs * 6, evenNulls * 10 <= pairs { return .utf16LittleEndian }
        if evenNulls * 10 >= pairs * 6, oddNulls * 10 <= pairs { return .utf16BigEndian }
        return nil
    }

    /// Strict UTF-8 validation without building a String.
    public static func isValidUTF8(_ data: Data) -> Bool {
        data.withUnsafeBytes { raw -> Bool in
            let bytes = raw.bindMemory(to: UInt8.self)
            var i = 0
            let n = bytes.count
            while i < n {
                let b0 = bytes[i]
                if b0 < 0x80 {
                    i += 1
                    continue
                }
                let length: Int
                let minimum: UInt32
                var scalar: UInt32
                switch b0 {
                case 0xC2...0xDF: length = 2; minimum = 0x80; scalar = UInt32(b0 & 0x1F)
                case 0xE0...0xEF: length = 3; minimum = 0x800; scalar = UInt32(b0 & 0x0F)
                case 0xF0...0xF4: length = 4; minimum = 0x10000; scalar = UInt32(b0 & 0x07)
                default: return false
                }
                guard i + length <= n else { return false }
                for k in 1..<length {
                    let b = bytes[i + k]
                    guard b & 0xC0 == 0x80 else { return false }
                    scalar = (scalar << 6) | UInt32(b & 0x3F)
                }
                guard scalar >= minimum, scalar <= 0x10FFFF, !(0xD800...0xDFFF).contains(scalar) else { return false }
                i += length
            }
            return true
        }
    }

    /// True if most high bytes are Hebrew letters (0xE0–0xFA in both
    /// Windows-1255 and ISO-8859-8) or Windows-1255 points and marks.
    static func looksHebrew(_ data: Data) -> Bool {
        var high = 0
        var hebrew = 0
        for byte in data where byte >= 0x80 {
            high += 1
            switch byte {
            case 0xE0...0xFA: hebrew += 1  // letters
            case 0xC0...0xD8: hebrew += 1  // Windows-1255 niqqud and Yiddish ligatures
            default: break
            }
        }
        return high > 0 && hebrew * 10 >= high * 6
    }

    /// ISO-8859-8 has no printable characters in 0x80–0x9F (C1 controls) and
    /// encodes LRM and RLM as 0xFD and 0xFE. Prefer it only with that evidence.
    static func looksLikeISO8859_8(_ data: Data) -> Bool {
        var hasC1 = false
        var hasMarks = false
        for byte in data {
            if (0x80...0x9F).contains(byte) { hasC1 = true }
            if byte == 0xFD || byte == 0xFE { hasMarks = true }
        }
        return !hasC1 && hasMarks
    }
}
