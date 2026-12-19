import Foundation

/// The text encodings the editor reads and writes.
public enum TextEncoding: String, Codable, CaseIterable, Sendable, Identifiable {
    case utf8
    case utf8WithBOM
    case utf16LittleEndian
    case utf16BigEndian
    case windows1255
    case iso8859_8
    case windows1252
    /// The "local code page", as Windows calls it. macOS has none, so it is
    /// resolved from the user's preferred languages (see `ansiCodePage`).
    case ansi

    public var id: String { rawValue }

    /// Name shown in the status bar and menus, following Notepad's wording.
    public var displayName: String {
        switch self {
        case .utf8: return "UTF-8"
        case .utf8WithBOM: return "UTF-8 with BOM"
        case .utf16LittleEndian: return "UTF-16 LE"
        case .utf16BigEndian: return "UTF-16 BE"
        case .windows1255: return "Hebrew (Windows-1255)"
        case .iso8859_8: return "Hebrew (ISO-8859-8)"
        case .windows1252: return "Western (Windows-1252)"
        case .ansi: return "ANSI"
        }
    }

    /// Short name for the status bar.
    public var shortName: String {
        switch self {
        case .windows1255: return "Windows-1255"
        case .iso8859_8: return "ISO-8859-8"
        case .windows1252: return "Windows-1252"
        default: return displayName
        }
    }

    /// The byte order mark written at the start of the file, if any.
    public var byteOrderMark: [UInt8] {
        switch self {
        case .utf8WithBOM: return [0xEF, 0xBB, 0xBF]
        case .utf16LittleEndian: return [0xFF, 0xFE]
        case .utf16BigEndian: return [0xFE, 0xFF]
        default: return []
        }
    }

    /// True for encodings that can represent every Unicode character.
    public var isUnicode: Bool {
        switch self {
        case .utf8, .utf8WithBOM, .utf16LittleEndian, .utf16BigEndian: return true
        default: return false
        }
    }

    /// The single-byte code page `ansi` stands for, given preferred languages.
    public static func ansiCodePage(preferredLanguages: [String] = Locale.preferredLanguages) -> TextEncoding {
        let primary = preferredLanguages.first.map { Locale(identifier: $0).language.languageCode?.identifier ?? "" } ?? ""
        switch primary {
        case "he", "iw", "yi": return .windows1255
        default: return .windows1252
        }
    }

    /// The Foundation encoding used to convert the text (without BOM).
    public func stringEncoding(preferredLanguages: [String] = Locale.preferredLanguages) -> String.Encoding {
        switch self {
        case .utf8, .utf8WithBOM: return .utf8
        case .utf16LittleEndian: return .utf16LittleEndian
        case .utf16BigEndian: return .utf16BigEndian
        case .windows1255: return Self.cfEncoding(CFStringEncodings.windowsHebrew)
        case .iso8859_8: return Self.cfEncoding(CFStringEncodings.isoLatinHebrew)
        case .windows1252: return .windowsCP1252
        case .ansi: return Self.ansiCodePage(preferredLanguages: preferredLanguages).stringEncoding()
        }
    }

    private static func cfEncoding(_ encoding: CFStringEncodings) -> String.Encoding {
        String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(encoding.rawValue)))
    }

    /// Encodings offered in pickers, in menu order.
    public static let pickerOrder: [TextEncoding] = [
        .utf8, .utf8WithBOM, .utf16LittleEndian, .utf16BigEndian, .ansi, .windows1255, .iso8859_8, .windows1252,
    ]
}
