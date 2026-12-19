import Foundation

/// A decoded file: LF-normalised text plus what is needed to write it back.
public struct DecodedText: Equatable, Sendable {
    /// The text with every line ending converted to LF.
    public var text: String
    public var encoding: TextEncoding
    /// The line ending to save with (the first one in the file, or the
    /// default for files with none).
    public var lineEnding: LineEnding
    /// True if the file mixed line endings; saving normalises them.
    public var hadMixedLineEndings: Bool
    /// True if some bytes could not be decoded and were replaced.
    public var hadDecodingErrors: Bool
}

public enum TextCodecError: Error, Equatable, LocalizedError {
    /// The text contains characters the encoding cannot represent.
    case unrepresentable(encoding: TextEncoding, firstOffendingCharacter: String)
    /// The bytes are not valid in the requested encoding.
    case undecodable(encoding: TextEncoding)

    public var errorDescription: String? {
        switch self {
        case let .unrepresentable(encoding, character):
            return "The text contains characters (such as “\(character)”) that can’t be saved in \(encoding.displayName)."
        case let .undecodable(encoding):
            return "The file can’t be read as \(encoding.displayName)."
        }
    }
}

/// Converts between file bytes and editor text.
public enum TextCodec {
    /// Decodes `data`, detecting the encoding unless one is given.
    ///
    /// When an explicit encoding is given ("Reopen with encoding"), invalid
    /// sequences are replaced with U+FFFD instead of failing, as Notepad does.
    public static func decode(
        _ data: Data,
        encoding explicit: TextEncoding? = nil,
        defaultLineEnding: LineEnding = .lf,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> DecodedText {
        // Fast path: valid UTF-8 without a BOM is detected and decoded in one
        // pass by Foundation's optimised validator.
        if explicit == nil || explicit == .utf8, EncodingDetector.detectBOM(data) == nil,
            EncodingDetector.detectBOMlessUTF16(data) == nil || explicit == .utf8,
            let text = String(data: data, encoding: .utf8)
        {
            return makeDecoded(raw: text, encoding: .utf8, defaultLineEnding: defaultLineEnding, hadErrors: false)
        }
        let encoding = explicit ?? EncodingDetector.detect(data)
        var body = data
        let bom = encoding.byteOrderMark
        if !bom.isEmpty, data.starts(with: bom) {
            body = data.dropFirst(bom.count)
        } else if encoding == .utf8, let detected = EncodingDetector.detectBOM(data), detected == .utf8WithBOM {
            body = data.dropFirst(3)
        }
        var hadErrors = false
        let raw: String
        if let strict = String(data: body, encoding: encoding.stringEncoding(preferredLanguages: preferredLanguages)) {
            raw = strict
        } else {
            hadErrors = true
            raw = lossyDecode(body, encoding: encoding, preferredLanguages: preferredLanguages)
        }
        return makeDecoded(raw: raw, encoding: encoding, defaultLineEnding: defaultLineEnding, hadErrors: hadErrors)
    }

    private static func makeDecoded(raw: String, encoding: TextEncoding, defaultLineEnding: LineEnding, hadErrors: Bool) -> DecodedText {
        let detection = LineEnding.detect(in: raw)
        return DecodedText(
            text: LineEnding.normalizeToLF(raw),
            encoding: encoding,
            lineEnding: detection.first ?? defaultLineEnding,
            hadMixedLineEndings: detection.isMixed,
            hadDecodingErrors: hadErrors
        )
    }

    /// Encodes LF-normalised `text` with the given line ending and encoding,
    /// including the byte order mark where the encoding has one.
    public static func encode(
        _ text: String,
        encoding: TextEncoding,
        lineEnding: LineEnding,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) throws -> Data {
        let body = lineEnding.apply(to: text)
        let stringEncoding = encoding.stringEncoding(preferredLanguages: preferredLanguages)
        guard let bytes = body.data(using: stringEncoding, allowLossyConversion: false) else {
            let offending = body.first { !String($0).canBeConverted(to: stringEncoding) }.map(String.init) ?? "?"
            throw TextCodecError.unrepresentable(encoding: encoding, firstOffendingCharacter: offending)
        }
        var data = Data(encoding.byteOrderMark)
        data.append(bytes)
        return data
    }

    /// True if `text` can be saved in `encoding` without loss.
    public static func canEncode(
        _ text: String, as encoding: TextEncoding, preferredLanguages: [String] = Locale.preferredLanguages
    ) -> Bool {
        text.canBeConverted(to: encoding.stringEncoding(preferredLanguages: preferredLanguages))
    }

    private static func lossyDecode(_ data: Data, encoding: TextEncoding, preferredLanguages: [String]) -> String {
        switch encoding {
        case .utf8, .utf8WithBOM:
            return String(decoding: data, as: UTF8.self)
        case .utf16LittleEndian, .utf16BigEndian:
            var units: [UInt16] = []
            units.reserveCapacity(data.count / 2)
            let bytes = [UInt8](data)
            var i = 0
            while i + 1 < bytes.count {
                let pair =
                    encoding == .utf16LittleEndian
                    ? UInt16(bytes[i]) | UInt16(bytes[i + 1]) << 8
                    : UInt16(bytes[i]) << 8 | UInt16(bytes[i + 1])
                units.append(pair)
                i += 2
            }
            var result = String(decoding: units, as: UTF16.self)
            if bytes.count % 2 == 1 { result.append("\u{FFFD}") }
            return result
        default:
            // Single-byte code pages: decode byte by byte; unmapped bytes
            // become U+FFFD.
            let stringEncoding = encoding.stringEncoding(preferredLanguages: preferredLanguages)
            var result = ""
            result.reserveCapacity(data.count)
            var run = Data()
            func flush() {
                if !run.isEmpty {
                    result += String(data: run, encoding: stringEncoding) ?? String(repeating: "\u{FFFD}", count: run.count)
                    run.removeAll(keepingCapacity: true)
                }
            }
            for byte in data {
                if String(data: Data([byte]), encoding: stringEncoding) == nil {
                    flush()
                    result.append("\u{FFFD}")
                } else {
                    run.append(byte)
                }
            }
            flush()
            return result
        }
    }
}
