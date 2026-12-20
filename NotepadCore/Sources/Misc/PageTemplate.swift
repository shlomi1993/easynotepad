import Foundation

/// Notepad's Page Setup header and footer codes.
///
/// | Code | Meaning |
/// |------|---------|
/// | `&f` | File name |
/// | `&p` | Page number |
/// | `&d` | Date |
/// | `&t` | Time |
/// | `&l`, `&c`, `&r` | Align what follows left, centre, or right |
/// | `&&` | An ampersand |
///
/// Text is centred until an alignment code says otherwise. Codes are not case
/// sensitive. An unknown code is kept as typed.
public enum PageTemplate {
    public static let defaultHeader = "&f"
    public static let defaultFooter = "Page &p"

    public struct Parts: Equatable, Sendable {
        public var left = ""
        public var center = ""
        public var right = ""

        public init(left: String = "", center: String = "", right: String = "") {
            self.left = left
            self.center = center
            self.right = right
        }

        public var isEmpty: Bool { left.isEmpty && center.isEmpty && right.isEmpty }
    }

    public static func expand(
        _ template: String, fileName: String, page: Int, date: Date = Date(), locale: Locale = .current, timeZone: TimeZone = .current
    ) -> Parts {
        var parts = Parts()
        var alignment = 1  // 0 left, 1 centre, 2 right
        func append(_ text: String) {
            switch alignment {
            case 0: parts.left += text
            case 2: parts.right += text
            default: parts.center += text
            }
        }
        func formatted(date dateStyle: DateFormatter.Style, time timeStyle: DateFormatter.Style) -> String {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.timeZone = timeZone
            formatter.dateStyle = dateStyle
            formatter.timeStyle = timeStyle
            return formatter.string(from: date)
        }
        var iterator = template.makeIterator()
        while let character = iterator.next() {
            guard character == "&" else {
                append(String(character))
                continue
            }
            guard let code = iterator.next() else {
                append("&")
                break
            }
            switch code.lowercased() {
            case "f": append(fileName)
            case "p": append(String(page))
            case "d": append(formatted(date: .short, time: .none))
            case "t": append(formatted(date: .none, time: .short))
            case "l": alignment = 0
            case "c": alignment = 1
            case "r": alignment = 2
            case "&": append("&")
            default: append("&" + String(code))
            }
        }
        return parts
    }
}
