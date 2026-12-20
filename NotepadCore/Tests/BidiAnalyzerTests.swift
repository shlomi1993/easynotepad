import XCTest

@testable import NotepadCore

/// A corpus of tricky mixed-direction strings, shared with the hosted TextKit
/// tests through `BidiCorpus` in the app test target (kept in sync by hand).
enum CoreBidiCorpus {
    struct Case {
        let name: String
        let text: String
        /// Expected first-strong direction (nil = no strong character).
        let firstStrong: WritingDirection?
    }

    static let cases: [Case] = [
        Case(name: "pure Hebrew", text: "שלום עולם", firstStrong: .rightToLeft),
        Case(name: "pure English", text: "Hello world", firstStrong: .leftToRight),
        Case(name: "Hebrew with English word", text: "אני משתמש ב-macOS כל יום", firstStrong: .rightToLeft),
        Case(name: "English with Hebrew word", text: "The word שלום means peace", firstStrong: .leftToRight),
        Case(name: "number first then Hebrew", text: "2024 היא שנה", firstStrong: .rightToLeft),
        Case(name: "numbers inside Hebrew", text: "יש לי 3 תפוחים ו-12 אגסים", firstStrong: .rightToLeft),
        Case(name: "phone number in Hebrew", text: "התקשר ל-03-1234567 עכשיו", firstStrong: .rightToLeft),
        Case(name: "parentheses at boundary", text: "(שלום) world", firstStrong: .rightToLeft),
        Case(name: "parentheses around English in Hebrew", text: "זה (test) עובד", firstStrong: .rightToLeft),
        Case(name: "punctuation at end of Hebrew", text: "שלום!", firstStrong: .rightToLeft),
        Case(name: "question in Hebrew ending English", text: "מה זה macOS?", firstStrong: .rightToLeft),
        Case(name: "URL in Hebrew", text: "בקרו ב-https://example.com/path?q=1 היום", firstStrong: .rightToLeft),
        Case(name: "email in Hebrew", text: "כתבו ל-user@example.com בבקשה", firstStrong: .rightToLeft),
        Case(name: "URL first", text: "https://example.co.il זה האתר", firstStrong: .leftToRight),
        Case(name: "empty line", text: "", firstStrong: nil),
        Case(name: "spaces only", text: "    ", firstStrong: nil),
        Case(name: "digits only", text: "12345", firstStrong: nil),
        Case(name: "neutral start then Hebrew", text: "--- שלום", firstStrong: .rightToLeft),
        Case(name: "neutral start then English", text: "... hello", firstStrong: .leftToRight),
        Case(name: "bullet then Hebrew", text: "• פריט ראשון", firstStrong: .rightToLeft),
        Case(name: "quote then Hebrew", text: "\"ציטוט\" said", firstStrong: .rightToLeft),
        Case(name: "Hebrew with niqqud", text: "שָׁלוֹם", firstStrong: .rightToLeft),
        Case(name: "Hebrew maqaf first", text: "\u{05BE}abc", firstStrong: .rightToLeft),
        Case(name: "geresh", text: "\u{05F3} abc", firstStrong: .rightToLeft),
        Case(name: "Arabic", text: "مرحبا بالعالم", firstStrong: .rightToLeft),
        Case(name: "Arabic-Indic digits then Latin", text: "١٢٣ abc", firstStrong: .leftToRight),
        Case(name: "Arabic question mark", text: "\u{061F}abc", firstStrong: .rightToLeft),
        Case(name: "Persian digits then Hebrew", text: "۱۲ שלום", firstStrong: .rightToLeft),
        Case(name: "LRM first", text: "\u{200E}שלום", firstStrong: .leftToRight),
        Case(name: "RLM first", text: "\u{200F}hello", firstStrong: .rightToLeft),
        Case(name: "ALM first", text: "\u{061C}hello", firstStrong: .rightToLeft),
        Case(name: "isolate skipped (RLI)", text: "\u{2067}שלום\u{2069} hello", firstStrong: .leftToRight),
        Case(name: "isolate skipped (LRI)", text: "\u{2066}hello\u{2069} שלום", firstStrong: .rightToLeft),
        Case(name: "FSI skipped", text: "\u{2068}abc\u{2069}", firstStrong: nil),
        Case(name: "nested isolates", text: "\u{2066}a\u{2067}ב\u{2069}c\u{2069}ד", firstStrong: .rightToLeft),
        Case(name: "unmatched PDI ignored", text: "\u{2069}abc", firstStrong: .leftToRight),
        Case(name: "embedding is not an isolate", text: "\u{202B}abc\u{202C}", firstStrong: .leftToRight),
        Case(name: "emoji then Hebrew", text: "😀 שלום", firstStrong: .rightToLeft),
        Case(name: "Greek", text: "Ωμέγα", firstStrong: .leftToRight),
        Case(name: "CJK", text: "漢字 שלום", firstStrong: .leftToRight),
        Case(name: "Syriac", text: "ܫܠܡܐ", firstStrong: .rightToLeft),
        Case(name: "presentation forms", text: "\u{FB2A}", firstStrong: .rightToLeft),
        Case(name: "Arabic presentation form B", text: "\u{FEFB}", firstStrong: .rightToLeft),
        Case(name: "math and currency only", text: "+ − = ₪ $ %", firstStrong: nil),
        Case(name: "tab and Hebrew", text: "\tשלום", firstStrong: .rightToLeft),
        Case(name: "stops at newline", text: "123\nשלום", firstStrong: nil),
        Case(name: "Adlam", text: "\u{1E900}", firstStrong: .rightToLeft),
    ]
}

final class BidiAnalyzerTests: XCTestCase {
    func testCorpusFirstStrongDirection() {
        for item in CoreBidiCorpus.cases {
            XCTAssertEqual(BidiAnalyzer.firstStrongDirection(item.text), item.firstStrong, item.name)
        }
    }

    func testResolvedDirectionFallsBack() {
        XCTAssertEqual(BidiAnalyzer.resolvedDirection(of: "123", fallback: .rightToLeft), .rightToLeft)
        XCTAssertEqual(BidiAnalyzer.resolvedDirection(of: "", fallback: .leftToRight), .leftToRight)
        XCTAssertEqual(BidiAnalyzer.resolvedDirection(of: "abc", fallback: .rightToLeft), .leftToRight)
        XCTAssertEqual(BidiAnalyzer.resolvedDirection(of: "אבג", fallback: .leftToRight), .rightToLeft)
    }

    func testStrongClassOfIndividualScalars() {
        XCTAssertEqual(BidiAnalyzer.strongClass(of: "a"), .leftToRight)
        XCTAssertEqual(BidiAnalyzer.strongClass(of: "א"), .rightToLeft)
        XCTAssertEqual(BidiAnalyzer.strongClass(of: "ب"), .arabicLetter)
        XCTAssertNil(BidiAnalyzer.strongClass(of: "1"))
        XCTAssertNil(BidiAnalyzer.strongClass(of: " "))
        XCTAssertNil(BidiAnalyzer.strongClass(of: "("))
        XCTAssertNil(BidiAnalyzer.strongClass(of: "\u{05B8}"), "niqqud is a nonspacing mark")
        XCTAssertNil(BidiAnalyzer.strongClass(of: "\u{0660}"), "Arabic-Indic digit is AN")
        XCTAssertNil(BidiAnalyzer.strongClass(of: "\u{06F1}"), "Extended Arabic-Indic digit is EN")
        XCTAssertNil(BidiAnalyzer.strongClass(of: "\u{060C}"), "Arabic comma is CS")
        XCTAssertNil(BidiAnalyzer.strongClass(of: "\u{05C1}"), "shin dot is a mark")
        XCTAssertEqual(BidiAnalyzer.strongClass(of: "\u{200E}"), .leftToRight)
        XCTAssertEqual(BidiAnalyzer.strongClass(of: "\u{200F}"), .rightToLeft)
        XCTAssertEqual(BidiAnalyzer.strongClass(of: "\u{061C}"), .arabicLetter)
        XCTAssertEqual(StrongBidiClass.arabicLetter.direction, .rightToLeft)
    }

    func testContainsRightToLeft() {
        XCTAssertTrue(BidiAnalyzer.containsRightToLeft("hello שלום"))
        XCTAssertTrue(BidiAnalyzer.containsRightToLeft("سلام"))
        XCTAssertFalse(BidiAnalyzer.containsRightToLeft("hello 123"))
    }

    func testParagraphRanges() {
        XCTAssertEqual(BidiAnalyzer.paragraphRanges(in: ""), [NSRange(location: 0, length: 0)])
        XCTAssertEqual(BidiAnalyzer.paragraphRanges(in: "abc"), [NSRange(location: 0, length: 3)])
        XCTAssertEqual(
            BidiAnalyzer.paragraphRanges(in: "ab\nשלום\n"),
            [NSRange(location: 0, length: 3), NSRange(location: 3, length: 5), NSRange(location: 8, length: 0)])
        XCTAssertEqual(
            BidiAnalyzer.paragraphRanges(in: "\n\n"),
            [NSRange(location: 0, length: 1), NSRange(location: 1, length: 1), NSRange(location: 2, length: 0)])
        XCTAssertEqual(
            BidiAnalyzer.paragraphRanges(in: "a\u{2029}b"),
            [NSRange(location: 0, length: 2), NSRange(location: 2, length: 1)])
    }

    func testFirstStrongOnSubstring() {
        let text = "abc שלום"
        let tail = text[text.index(text.startIndex, offsetBy: 4)...]
        XCTAssertEqual(BidiAnalyzer.firstStrongDirection(tail), .rightToLeft)
    }

    func testWritingDirectionHelpers() {
        XCTAssertEqual(WritingDirection.leftToRight.toggled, .rightToLeft)
        XCTAssertEqual(WritingDirection.rightToLeft.toggled, .leftToRight)
        XCTAssertEqual(WritingDirection.leftToRight.shortLabel, "LTR")
        XCTAssertEqual(WritingDirection.rightToLeft.shortLabel, "RTL")
        XCTAssertEqual(WritingDirection.leftToRight.displayName, "Left to Right")
        XCTAssertEqual(WritingDirection.rightToLeft.displayName, "Right to Left")
        XCTAssertEqual(DirectionCommand.toggle.apply(to: .leftToRight), .rightToLeft)
        XCTAssertEqual(DirectionCommand.set(.leftToRight).apply(to: .rightToLeft), .leftToRight)
    }

    func testControlCharacters() {
        XCTAssertEqual(UnicodeControlCharacter.allCases.count, 14)
        XCTAssertEqual(UnicodeControlCharacter.leftToRightMark.character, "\u{200E}")
        XCTAssertEqual(UnicodeControlCharacter.rightToLeftMark.abbreviation, "RLM")
        XCTAssertEqual(UnicodeControlCharacter.popDirectionalIsolate.scalar.value, 0x2069)
        XCTAssertEqual(UnicodeControlCharacter.firstStrongIsolate.menuTitle, "FSI — First strong isolate (U+2068)")
        XCTAssertEqual(UnicodeControlCharacter(scalar: "\u{202E}"), .rightToLeftOverride)
        XCTAssertNil(UnicodeControlCharacter(scalar: "a"))
        let grouped =
            UnicodeControlCharacter.marks + UnicodeControlCharacter.embeddings + UnicodeControlCharacter.isolates
            + UnicodeControlCharacter.joiners
        XCTAssertEqual(Set(grouped), Set(UnicodeControlCharacter.allCases))
        for item in UnicodeControlCharacter.allCases {
            XCTAssertFalse(item.name.isEmpty)
            XCTAssertEqual(item.id, item.abbreviation)
            XCTAssertEqual(item.character.unicodeScalars.count, 1)
        }
    }

    func testControlCharacterOccurrencesAndMarkers() {
        let text = "a\u{200F}שלום\u{2067}abc\u{2069} \u{200D}x\u{202A}" as NSString
        let found = UnicodeControlCharacter.occurrences(in: text, range: NSRange(location: 0, length: text.length))
        XCTAssertEqual(found.map(\.offset), [1, 6, 10, 12, 14])
        XCTAssertEqual(
            found.map(\.character),
            [.rightToLeftMark, .rightToLeftIsolate, .popDirectionalIsolate, .zeroWidthJoiner, .leftToRightEmbedding])
        XCTAssertEqual(found.map(\.character.marker), [.rightToLeft, .rightToLeft, .pop, .joiner, .leftToRight])
        // A sub-range, and a range past the end, are handled.
        XCTAssertEqual(UnicodeControlCharacter.occurrences(in: text, range: NSRange(location: 2, length: 8)).map(\.offset), [6])
        XCTAssertEqual(UnicodeControlCharacter.occurrences(in: text, range: NSRange(location: 11, length: 100)).count, 2)
        XCTAssertTrue(UnicodeControlCharacter.occurrences(in: "plain text", range: NSRange(location: 0, length: 10)).isEmpty)
        XCTAssertEqual(UnicodeControlCharacter.firstStrongIsolate.marker, .firstStrong)
        for item in UnicodeControlCharacter.allCases {
            XCTAssertTrue(UnicodeControlCharacter.characterSet.contains(item.scalar))
        }
    }
}
