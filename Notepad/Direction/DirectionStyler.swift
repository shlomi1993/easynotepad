import AppKit
import NotepadCore

extension WritingDirection {
    var nsWritingDirection: NSWritingDirection {
        self == .leftToRight ? .leftToRight : .rightToLeft
    }

    init(_ direction: NSWritingDirection, fallback: WritingDirection) {
        switch direction {
        case .leftToRight: self = .leftToRight
        case .rightToLeft: self = .rightToLeft
        default: self = fallback
        }
    }
}

/// Applies writing direction to a text storage as paragraph styles.
///
/// Every paragraph gets an explicit `baseWritingDirection` and `.natural`
/// alignment, so alignment always follows direction (RTL text sits on the
/// right). Never `.natural` direction: an empty paragraph would then follow the
/// system language instead of the document.
enum DirectionStyler {
    static func paragraphStyle(for direction: WritingDirection) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.baseWritingDirection = direction.nsWritingDirection
        style.alignment = .natural
        return style.copy() as! NSParagraphStyle
    }

    /// The direction a paragraph should have.
    static func direction(
        forParagraph range: NSRange, in string: NSString, document: WritingDirection, mode: DirectionMode
    ) -> WritingDirection {
        switch mode {
        case .document:
            return document
        case .autoPerParagraph:
            let text = string.substring(with: range)
            return BidiAnalyzer.resolvedDirection(of: text, fallback: document)
        }
    }

    /// Restyles every paragraph. In document mode this is one attribute run.
    static func applyAll(to storage: NSTextStorage, document: WritingDirection, mode: DirectionMode) {
        let whole = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        switch mode {
        case .document:
            storage.addAttribute(.paragraphStyle, value: paragraphStyle(for: document), range: whole)
        case .autoPerParagraph:
            applyAuto(to: storage, in: whole, document: document)
        }
        storage.endEditing()
    }

    /// Restyles the paragraphs touched by an edit.
    static func applyEdited(range edited: NSRange, to storage: NSTextStorage, document: WritingDirection, mode: DirectionMode) {
        guard storage.length > 0 else { return }
        let string = storage.string as NSString
        let clamped = NSRange(
            location: min(edited.location, storage.length),
            length: min(edited.length, storage.length - min(edited.location, storage.length)))
        let paragraphs = string.paragraphRange(for: clamped)
        switch mode {
        case .document:
            let style = paragraphStyle(for: document)
            if !hasStyle(style, in: paragraphs, of: storage) {
                storage.addAttribute(.paragraphStyle, value: style, range: paragraphs)
            }
        case .autoPerParagraph:
            applyAuto(to: storage, in: paragraphs, document: document)
        }
    }

    private static func applyAuto(to storage: NSTextStorage, in range: NSRange, document: WritingDirection) {
        let string = storage.string as NSString
        let ltr = paragraphStyle(for: .leftToRight)
        let rtl = paragraphStyle(for: .rightToLeft)
        string.enumerateSubstrings(in: range, options: [.byParagraphs]) { substring, _, enclosing, _ in
            let direction = BidiAnalyzer.resolvedDirection(of: substring ?? "", fallback: document)
            let style = direction == .leftToRight ? ltr : rtl
            if !hasStyle(style, in: enclosing, of: storage) {
                storage.addAttribute(.paragraphStyle, value: style, range: enclosing)
            }
        }
    }

    private static func hasStyle(_ style: NSParagraphStyle, in range: NSRange, of storage: NSTextStorage) -> Bool {
        guard range.length > 0 else { return true }
        var effective = NSRange()
        let current =
            storage.attribute(.paragraphStyle, at: range.location, longestEffectiveRange: &effective, in: range) as? NSParagraphStyle
        return current?.baseWritingDirection == style.baseWritingDirection && current?.alignment == style.alignment
            && NSMaxRange(effective) >= NSMaxRange(range)
    }

    /// The direction of the paragraph at a location, as laid out.
    static func paragraphDirection(at location: Int, in storage: NSTextStorage, fallback: WritingDirection) -> WritingDirection {
        guard storage.length > 0 else { return fallback }
        let index = min(location, storage.length - 1)
        let style = storage.attribute(.paragraphStyle, at: index, effectiveRange: nil) as? NSParagraphStyle
        return WritingDirection(style?.baseWritingDirection ?? .natural, fallback: fallback)
    }
}
