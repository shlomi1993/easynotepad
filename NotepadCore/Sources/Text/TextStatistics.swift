import Foundation

/// The character count shown in the status bar.
public enum TextStatistics {
    /// Notepad's status bar text: "1,234 characters", or "12 of 1,234
    /// characters" with a selection.
    ///
    /// Counts are user-perceived characters for documents up to
    /// `exactLimit` UTF-16 units and UTF-16 units beyond that, so the count
    /// stays instant in huge files. Line endings count as one character.
    public static func characterCountLabel(total: Int, selected: Int, locale: Locale = .current) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = locale
        let totalText = formatter.string(from: NSNumber(value: total)) ?? "\(total)"
        let noun = total == 1 ? "character" : "characters"
        if selected > 0 {
            let selectedText = formatter.string(from: NSNumber(value: selected)) ?? "\(selected)"
            return "\(selectedText) of \(totalText) \(noun)"
        }
        return "\(totalText) \(noun)"
    }

    /// Above this many UTF-16 units, counting falls back to UTF-16 length.
    public static let exactLimit = 300_000

    /// Number of characters in `text` (grapheme clusters when small enough).
    public static func characterCount(of text: NSString, range: NSRange? = nil) -> Int {
        let range = range ?? NSRange(location: 0, length: text.length)
        guard range.length > 0 else { return 0 }
        guard range.length <= exactLimit else { return range.length }
        var count = 0
        text.enumerateSubstrings(in: range, options: [.byComposedCharacterSequences, .substringNotRequired]) { _, _, _, _ in
            count += 1
        }
        return count
    }
}
