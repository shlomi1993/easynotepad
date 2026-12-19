import Foundation

/// Notepad's Time/Date (F5) text and its `.LOG` feature.
public enum DateStamp {
    /// Time then date, both in the locale's short style, as Notepad inserts
    /// them, e.g. "5:42 PM 12/19/2026" in US English.
    public static func string(for date: Date = Date(), locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        let time = DateFormatter()
        time.locale = locale
        time.timeZone = timeZone
        time.dateStyle = .none
        time.timeStyle = .short
        let day = DateFormatter()
        day.locale = locale
        day.timeZone = timeZone
        day.dateStyle = .short
        day.timeStyle = .none
        return time.string(from: date) + " " + day.string(from: date)
    }

    /// True if the document starts with ".LOG" (uppercase, at the very start),
    /// which makes Notepad append a time stamp whenever the file is opened.
    public static func isLogDocument(_ text: String) -> Bool {
        text.hasPrefix(".LOG")
    }

    /// The text to append to a `.LOG` document on open: a line break if the
    /// text does not end with one, the stamp, and a line break.
    public static func logAppendix(
        for text: String, date: Date = Date(), locale: Locale = .current, timeZone: TimeZone = .current
    ) -> String {
        let lead = text.hasSuffix("\n") ? "" : "\n"
        return lead + string(for: date, locale: locale, timeZone: timeZone) + "\n"
    }
}
