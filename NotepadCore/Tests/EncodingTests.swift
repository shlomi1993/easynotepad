import XCTest

@testable import NotepadCore

final class EncodingTests: XCTestCase {
    let hebrew = "שלום עולם! Hello, world. 123"
    /// "שלום" in Windows-1255 / ISO-8859-8: ש=0xF9 ל=0xEC ו=0xE5 ם=0xED.
    let shalom1255: [UInt8] = [0xF9, 0xEC, 0xE5, 0xED]

    // MARK: Detection

    func testEmptyIsUTF8() {
        XCTAssertEqual(EncodingDetector.detect(Data()), .utf8)
    }

    func testDetectsBOMs() {
        XCTAssertEqual(EncodingDetector.detect(Data([0xEF, 0xBB, 0xBF, 0x41])), .utf8WithBOM)
        XCTAssertEqual(EncodingDetector.detect(Data([0xFF, 0xFE, 0x41, 0x00])), .utf16LittleEndian)
        XCTAssertEqual(EncodingDetector.detect(Data([0xFE, 0xFF, 0x00, 0x41])), .utf16BigEndian)
        XCTAssertNil(EncodingDetector.detectBOM(Data([0x41])))
    }

    func testDetectsBOMlessUTF16() {
        let le = "Hello world, plain ASCII text".data(using: .utf16LittleEndian)!
        let be = "Hello world, plain ASCII text".data(using: .utf16BigEndian)!
        XCTAssertEqual(EncodingDetector.detect(le), .utf16LittleEndian)
        XCTAssertEqual(EncodingDetector.detect(be), .utf16BigEndian)
        // Odd length is never UTF-16.
        XCTAssertNil(EncodingDetector.detectBOMlessUTF16(Data([0x41, 0x00, 0x42])))
        // Too short.
        XCTAssertNil(EncodingDetector.detectBOMlessUTF16(Data([0x41, 0x00])))
    }

    func testDetectsUTF8() {
        XCTAssertEqual(EncodingDetector.detect(Data(hebrew.utf8)), .utf8)
        XCTAssertEqual(EncodingDetector.detect(Data("plain ascii".utf8)), .utf8)
        XCTAssertEqual(EncodingDetector.detect(Data("emoji 😀 and 中文".utf8)), .utf8)
    }

    func testRejectsInvalidUTF8() {
        XCTAssertFalse(EncodingDetector.isValidUTF8(Data([0xC0, 0x80])), "overlong")
        XCTAssertFalse(EncodingDetector.isValidUTF8(Data([0xE0, 0x80, 0x80])), "overlong 3-byte")
        XCTAssertFalse(EncodingDetector.isValidUTF8(Data([0xED, 0xA0, 0x80])), "surrogate")
        XCTAssertFalse(EncodingDetector.isValidUTF8(Data([0xF4, 0x90, 0x80, 0x80])), "above U+10FFFF")
        XCTAssertFalse(EncodingDetector.isValidUTF8(Data([0xE2, 0x82])), "truncated")
        XCTAssertFalse(EncodingDetector.isValidUTF8(Data([0xE2, 0x41, 0x41])), "bad continuation")
        XCTAssertFalse(EncodingDetector.isValidUTF8(Data([0xFF])), "invalid lead")
        XCTAssertTrue(EncodingDetector.isValidUTF8(Data([0xF0, 0x9F, 0x98, 0x80])), "emoji")
    }

    func testDetectsWindows1255Hebrew() {
        var data = Data("Name: ".utf8)
        data.append(contentsOf: shalom1255)
        data.append(contentsOf: [0x20, 0xE0, 0xE1, 0xE2])  // אבג
        XCTAssertEqual(EncodingDetector.detect(data), .windows1255)
    }

    func testDetectsWindows1255WithNiqqudAndShekel() {
        // שָׁלוֹם with qamats (0xC8), shin dot (0xD1), holam (0xC9), plus ₪ (0xA4).
        let data = Data([0xF9, 0xD1, 0xC8, 0xEC, 0xE5, 0xC9, 0xED, 0x20, 0xA4])
        XCTAssertEqual(EncodingDetector.detect(data), .windows1255)
        XCTAssertEqual(TextCodec.decode(data).text, "שׁ\u{05B8}לו\u{05B9}ם ₪")
    }

    func testDetectsISO8859_8WhenMarksPresentAndNoC1() {
        var data = Data(shalom1255)
        data.append(0xFE)  // RLM in ISO-8859-8
        XCTAssertEqual(EncodingDetector.detect(data), .iso8859_8)
    }

    func testPrefers1255WhenC1BytesPresent() {
        var data = Data(shalom1255)
        data.append(contentsOf: [0xFE, 0x96])  // 0x96 = en dash in 1255, C1 in 8859-8
        XCTAssertEqual(EncodingDetector.detect(data), .windows1255)
    }

    func testFallsBackToANSIForLatin1Bytes() {
        let data = Data([0x63, 0x61, 0x66, 0xE9, 0x20, 0x6E, 0x61, 0xEF, 0x76, 0x65, 0x20, 0xA9, 0xB0])  // café naïve ©°
        XCTAssertEqual(EncodingDetector.detect(data), .ansi)
    }

    // MARK: Round trips

    func testRoundTripAllUnicodeEncodings() throws {
        let text = "שלום world\n😀 emoji\nlast"
        for encoding in [TextEncoding.utf8, .utf8WithBOM, .utf16LittleEndian, .utf16BigEndian] {
            let data = try TextCodec.encode(text, encoding: encoding, lineEnding: .lf)
            XCTAssertTrue(data.starts(with: encoding.byteOrderMark), "\(encoding) BOM")
            let decoded = TextCodec.decode(data)
            XCTAssertEqual(decoded.encoding, encoding, "\(encoding) detected")
            XCTAssertEqual(decoded.text, text, "\(encoding) text")
            XCTAssertFalse(decoded.hadDecodingErrors)
        }
    }

    func testRoundTripWindows1255ByteExact() throws {
        let original = Data(shalom1255 + [0x0D, 0x0A] + Array("abc".utf8) + [0x0D, 0x0A])
        let decoded = TextCodec.decode(original)
        XCTAssertEqual(decoded.encoding, .windows1255)
        XCTAssertEqual(decoded.text, "שלום\nabc\n")
        XCTAssertEqual(decoded.lineEnding, .crlf)
        let saved = try TextCodec.encode(decoded.text, encoding: decoded.encoding, lineEnding: decoded.lineEnding)
        XCTAssertEqual(saved, original)
    }

    func testRoundTripISO8859_8() throws {
        let text = "שלום abc"
        let data = try TextCodec.encode(text, encoding: .iso8859_8, lineEnding: .lf)
        XCTAssertEqual(Array(data.prefix(4)), shalom1255)
        XCTAssertEqual(TextCodec.decode(data, encoding: .iso8859_8).text, text)
    }

    func testRoundTripWindows1252() throws {
        let text = "café €"
        let data = try TextCodec.encode(text, encoding: .windows1252, lineEnding: .lf)
        XCTAssertEqual(Array(data), [0x63, 0x61, 0x66, 0xE9, 0x20, 0x80])
        XCTAssertEqual(TextCodec.decode(data, encoding: .windows1252).text, text)
    }

    func testUTF8WithBOMIsPreserved() throws {
        let data = Data([0xEF, 0xBB, 0xBF] + Array("hi\r\n".utf8))
        let decoded = TextCodec.decode(data)
        XCTAssertEqual(decoded.encoding, .utf8WithBOM)
        XCTAssertEqual(decoded.text, "hi\n")
        XCTAssertEqual(try TextCodec.encode(decoded.text, encoding: decoded.encoding, lineEnding: decoded.lineEnding), data)
    }

    func testReopenUTF8BOMFileAsPlainUTF8DropsBOM() {
        let data = Data([0xEF, 0xBB, 0xBF] + Array("hi".utf8))
        let decoded = TextCodec.decode(data, encoding: .utf8)
        XCTAssertEqual(decoded.text, "hi")
    }

    func testReopenWithWrongEncodingIsLossyButDoesNotFail() {
        // 1255 bytes forced to UTF-8.
        let decoded = TextCodec.decode(Data(shalom1255), encoding: .utf8)
        XCTAssertTrue(decoded.hadDecodingErrors)
        XCTAssertTrue(decoded.text.contains("\u{FFFD}"))
        // UTF-8 Hebrew forced to Windows-1255 decodes to mojibake, not an error.
        let mojibake = TextCodec.decode(Data("ש".utf8), encoding: .windows1255)
        XCTAssertNotEqual(mojibake.text, "ש")
    }

    func testLossyUTF16OddLength() {
        let decoded = TextCodec.decode(Data([0x41, 0x00, 0x00, 0xD8, 0x42]), encoding: .utf16LittleEndian)
        XCTAssertTrue(decoded.hadDecodingErrors)
        XCTAssertTrue(decoded.text.hasPrefix("A"))
        XCTAssertTrue(decoded.text.hasSuffix("\u{FFFD}"))
        let be = TextCodec.decode(Data([0x00, 0x41, 0xD8, 0x00]), encoding: .utf16BigEndian)
        XCTAssertTrue(be.hadDecodingErrors)
        XCTAssertTrue(be.text.hasPrefix("A"))
    }

    func testLossySingleByteUnmappedBytes() {
        // 0xFB is unassigned in Windows-1255.
        let decoded = TextCodec.decode(Data([0xF9, 0xFB, 0xEC]), encoding: .windows1255)
        XCTAssertEqual(decoded.text, "ש\u{FFFD}ל")
        XCTAssertTrue(decoded.hadDecodingErrors)
    }

    func testUnrepresentableCharacterThrows() {
        XCTAssertThrowsError(try TextCodec.encode("שלום 😀", encoding: .windows1255, lineEnding: .lf)) { error in
            guard case TextCodecError.unrepresentable(let encoding, let character) = error else {
                return XCTFail("unexpected \(error)")
            }
            XCTAssertEqual(encoding, .windows1255)
            XCTAssertEqual(character, "😀")
            XCTAssertNotNil((error as? LocalizedError)?.errorDescription)
        }
        XCTAssertFalse(TextCodec.canEncode("😀", as: .windows1255))
        XCTAssertTrue(TextCodec.canEncode("שלום", as: .windows1255))
        XCTAssertNotNil(TextCodecError.undecodable(encoding: .utf8).errorDescription)
    }

    // MARK: Encoding metadata

    func testANSIResolvesFromLanguage() {
        XCTAssertEqual(TextEncoding.ansiCodePage(preferredLanguages: ["he-IL"]), .windows1255)
        XCTAssertEqual(TextEncoding.ansiCodePage(preferredLanguages: ["en-US", "he"]), .windows1252)
        XCTAssertEqual(TextEncoding.ansiCodePage(preferredLanguages: []), .windows1252)
        let hebrewANSI = TextEncoding.ansi.stringEncoding(preferredLanguages: ["he"])
        XCTAssertEqual(hebrewANSI, TextEncoding.windows1255.stringEncoding())
        XCTAssertEqual(TextCodec.decode(Data(shalom1255), encoding: .ansi, preferredLanguages: ["he"]).text, "שלום")
    }

    func testHebrewCodePagesAreAvailable() {
        for encoding in [TextEncoding.windows1255, .iso8859_8, .windows1252] {
            let cf = CFStringConvertNSStringEncodingToEncoding(encoding.stringEncoding().rawValue)
            XCTAssertTrue(CFStringIsEncodingAvailable(cf), "\(encoding)")
        }
    }

    func testDisplayNames() {
        for encoding in TextEncoding.allCases {
            XCTAssertFalse(encoding.displayName.isEmpty)
            XCTAssertFalse(encoding.shortName.isEmpty)
            XCTAssertEqual(encoding.id, encoding.rawValue)
        }
        XCTAssertEqual(TextEncoding.utf8.displayName, "UTF-8")
        XCTAssertEqual(TextEncoding.windows1255.shortName, "Windows-1255")
        XCTAssertEqual(Set(TextEncoding.pickerOrder), Set(TextEncoding.allCases))
        XCTAssertTrue(TextEncoding.utf16BigEndian.isUnicode)
        XCTAssertFalse(TextEncoding.windows1255.isUnicode)
    }
}
