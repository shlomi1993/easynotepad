import XCTest

@testable import NotepadCore

final class UnicodeConversionTests: XCTestCase {
    private func convert(_ text: String, _ location: Int, _ length: Int = 0) -> String? {
        let ns = text as NSString
        guard let edit = UnicodeConversion.edit(in: ns, selection: NSRange(location: location, length: length)) else { return nil }
        return ns.replacingCharacters(in: edit.range, with: edit.replacement)
    }

    func testHexBeforeCaretBecomesCharacter() {
        XCTAssertEqual(convert("abc 5d0", 7), "abc א")
        XCTAssertEqual(convert("x U+05D0", 8), "x א")
        XCTAssertEqual(convert("u+1F600", 7), "😀")
        XCTAssertEqual(convert("41", 2), "A")
        // At most six digits are used.
        XCTAssertEqual(convert("1000041", 7), "1A")
    }

    func testCharacterBeforeCaretBecomesCode() {
        XCTAssertEqual(convert("שלום", 4), "שלו05DD")
        XCTAssertEqual(convert("hi😀", 4), "hi1F600")
        XCTAssertEqual(convert("x\u{200F}", 2), "x200F")
        // A non-hex letter is converted, not read as a code.
        XCTAssertEqual(convert("z", 1), "007A")
    }

    func testRoundTrip() {
        let once = convert("א", 1)!
        XCTAssertEqual(once, "05D0")
        XCTAssertEqual(convert(once, 4), "א")
    }

    func testSelection() {
        XCTAssertEqual(convert("a 05D0 b", 2, 4), "a א b")
        XCTAssertEqual(convert("a א b", 2, 1), "a 05D0 b")
        XCTAssertNil(convert("hello", 0, 5), "several characters that are not a code")
    }

    func testNothingToConvert() {
        XCTAssertNil(convert("", 0))
        XCTAssertNil(UnicodeConversion.edit(in: "abc", selection: NSRange(location: 2, length: 5)))
        // A lone trailing surrogate after a letter is not converted (and does not crash).
        let broken = NSString(characters: [0x7A, 0xDC00], length: 2)
        XCTAssertNil(UnicodeConversion.edit(in: broken, selection: NSRange(location: 2, length: 0)))
    }

    func testInvalidCodes() {
        XCTAssertNil(UnicodeConversion.character(forCode: "D800"), "surrogate")
        XCTAssertNil(UnicodeConversion.character(forCode: "110000"), "beyond Unicode")
        XCTAssertNil(UnicodeConversion.character(forCode: "1F"), "control character")
        XCTAssertNil(UnicodeConversion.character(forCode: "U+"))
        XCTAssertNil(UnicodeConversion.character(forCode: "1234567"))
        XCTAssertEqual(UnicodeConversion.code(for: "A"), "0041")
    }
}
