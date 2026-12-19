import AppKit

/// Editor fonts with a Hebrew-capable fallback.
///
/// SF Mono (the monospaced system font) has no Hebrew glyphs, so Core Text
/// would fall back to a proportional face. Courier New on macOS is fixed-pitch
/// and covers Hebrew, so it goes first in the cascade list, then Arial Hebrew.
enum EditorFont {
    static let hebrewSample = CharacterSet(charactersIn: "אבגדהוזחטיכלמנסעפצקרשתךםןףץ")
    static let hebrewFallbackNames = ["CourierNewPSMT", "ArialHebrew", "ArialHebrewScholar"]

    static func font(name: String?, size: CGFloat) -> NSFont {
        let base = name.flatMap { NSFont(name: $0, size: size) } ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        return withHebrewFallback(base)
    }

    static func coversHebrew(_ font: NSFont) -> Bool {
        hebrewSample.isSubset(of: font.coveredCharacterSet)
    }

    /// Adds a cascade list of Hebrew-capable faces unless the font already
    /// covers Hebrew.
    static func withHebrewFallback(_ font: NSFont) -> NSFont {
        guard !coversHebrew(font) else { return font }
        let cascade = hebrewFallbackNames.compactMap { name -> NSFontDescriptor? in
            guard let candidate = NSFont(name: name, size: font.pointSize), coversHebrew(candidate) else { return nil }
            return candidate.fontDescriptor
        }
        guard !cascade.isEmpty else { return font }
        let descriptor = font.fontDescriptor.addingAttributes([.cascadeList: cascade])
        return NSFont(descriptor: descriptor, size: font.pointSize) ?? font
    }

    /// The face that will draw Hebrew text with this font.
    static func hebrewRenderingFontName(for font: NSFont) -> String? {
        let attributed = NSAttributedString(string: "שלום", attributes: [.font: font])
        let line = CTLineCreateWithAttributedString(attributed)
        guard let run = (CTLineGetGlyphRuns(line) as? [CTRun])?.first else { return nil }
        let attributes = CTRunGetAttributes(run) as NSDictionary
        guard let runFont = attributes[kCTFontAttributeName] else { return nil }
        // Core Text always stores a CTFont under this key.
        return CTFontCopyPostScriptName(runFont as! CTFont) as String
    }
}
