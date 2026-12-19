import XCTest

@testable import NotepadCore

final class LineEndingTests: XCTestCase {
    func testDetection() {
        XCTAssertEqual(LineEnding.detect(in: "a\r\nb\r\n").first, .crlf)
        XCTAssertEqual(LineEnding.detect(in: "a\nb").first, .lf)
        XCTAssertEqual(LineEnding.detect(in: "a\rb").first, .cr)
        XCTAssertEqual(LineEnding.detect(in: "a\r").first, .cr)
        XCTAssertNil(LineEnding.detect(in: "no newline").first)
        XCTAssertNil(LineEnding.detect(in: "").first)
    }

    func testMixedDetectionReportsFirstAndCounts() {
        let detection = LineEnding.detect(in: "a\nb\r\nc\rd\r\n")
        XCTAssertEqual(detection.first, .lf)
        XCTAssertEqual(detection.lfCount, 1)
        XCTAssertEqual(detection.crlfCount, 2)
        XCTAssertEqual(detection.crCount, 1)
        XCTAssertTrue(detection.isMixed)
        XCTAssertFalse(LineEnding.detect(in: "a\r\nb\r\n").isMixed)
    }

    func testCRFollowedByCRLF() {
        let detection = LineEnding.detect(in: "a\r\r\nb")
        XCTAssertEqual(detection.crCount, 1)
        XCTAssertEqual(detection.crlfCount, 1)
        XCTAssertEqual(LineEnding.normalizeToLF("a\r\r\nb"), "a\n\nb")
    }

    func testNormalizeAndApply() {
        XCTAssertEqual(LineEnding.normalizeToLF("a\r\nb\rc\n"), "a\nb\nc\n")
        XCTAssertEqual(LineEnding.normalizeToLF("plain\n"), "plain\n")
        XCTAssertEqual(LineEnding.crlf.apply(to: "a\nb\n"), "a\r\nb\r\n")
        XCTAssertEqual(LineEnding.cr.apply(to: "a\nb"), "a\rb")
        XCTAssertEqual(LineEnding.lf.apply(to: "a\nb"), "a\nb")
    }

    func testPreservationThroughCodec() throws {
        for ending in LineEnding.allCases {
            let original = "שלום\(ending.sequence)world\(ending.sequence)"
            let data = Data(original.utf8)
            let decoded = TextCodec.decode(data)
            XCTAssertEqual(decoded.lineEnding, ending)
            XCTAssertEqual(decoded.text, "שלום\nworld\n")
            XCTAssertEqual(try TextCodec.encode(decoded.text, encoding: decoded.encoding, lineEnding: decoded.lineEnding), data)
        }
    }

    func testMixedFileIsNormalisedToFirstEnding() throws {
        let decoded = TextCodec.decode(Data("a\r\nb\nc\r\n".utf8))
        XCTAssertTrue(decoded.hadMixedLineEndings)
        XCTAssertEqual(decoded.lineEnding, .crlf)
        XCTAssertEqual(try TextCodec.encode(decoded.text, encoding: .utf8, lineEnding: decoded.lineEnding), Data("a\r\nb\r\nc\r\n".utf8))
    }

    func testFileWithoutNewlineUsesDefault() {
        XCTAssertEqual(TextCodec.decode(Data("abc".utf8), defaultLineEnding: .crlf).lineEnding, .crlf)
        XCTAssertEqual(TextCodec.decode(Data("abc".utf8)).lineEnding, .lf)
    }

    func testUTF16LineEndings() throws {
        let data = try TextCodec.encode("a\nב", encoding: .utf16LittleEndian, lineEnding: .crlf)
        XCTAssertEqual(Array(data), [0xFF, 0xFE, 0x61, 0x00, 0x0D, 0x00, 0x0A, 0x00, 0xD1, 0x05])
        let decoded = TextCodec.decode(data)
        XCTAssertEqual(decoded.lineEnding, .crlf)
        XCTAssertEqual(decoded.text, "a\nב")
    }

    func testDisplayNames() {
        XCTAssertEqual(LineEnding.crlf.displayName, "Windows (CRLF)")
        XCTAssertEqual(LineEnding.lf.displayName, "Unix (LF)")
        XCTAssertEqual(LineEnding.cr.displayName, "Macintosh (CR)")
        XCTAssertEqual(LineEnding.cr.id, "cr")
    }
}

final class LineIndexTests: XCTestCase {
    func testBasicLookup() {
        let index = LineIndex("ab\ncd\n\nשלום")
        XCTAssertEqual(index.lineCount, 4)
        XCTAssertEqual(index.lineStarts, [0, 3, 6, 7])
        XCTAssertEqual(index.lineColumn(at: 0), LineColumn(line: 1, column: 1))
        XCTAssertEqual(index.lineColumn(at: 2), LineColumn(line: 1, column: 3))
        XCTAssertEqual(index.lineColumn(at: 3), LineColumn(line: 2, column: 1))
        XCTAssertEqual(index.lineColumn(at: 6), LineColumn(line: 3, column: 1))
        XCTAssertEqual(index.lineColumn(at: 11), LineColumn(line: 4, column: 5))
        XCTAssertEqual(index.lineColumn(at: 999), LineColumn(line: 4, column: 5), "clamped")
        XCTAssertEqual(index.lineColumn(at: -5), LineColumn(line: 1, column: 1), "clamped")
        XCTAssertEqual(index.offset(ofLine: 2), 3)
        XCTAssertEqual(index.offset(ofLine: 0), 0)
        XCTAssertEqual(index.offset(ofLine: 99), 7)
        XCTAssertEqual(LineColumn(line: 3, column: 7).description, "Ln 3, Col 7")
    }

    func testEmptyText() {
        let index = LineIndex("")
        XCTAssertEqual(index.lineCount, 1)
        XCTAssertEqual(index.lineColumn(at: 0), LineColumn(line: 1, column: 1))
        XCTAssertEqual(LineIndex().lineStarts, [0])
    }

    func testIncrementalEditsMatchRebuild() {
        var generator = SeededGenerator(seed: 42)
        let alphabet = Array("ab\nש \n12")
        let text = NSMutableString(string: "hello\nworld\n")
        var index = LineIndex(text: text)
        for step in 0..<2000 {
            let length = text.length
            let location = Int.random(in: 0...length, using: &generator)
            let deleteLength = Int.random(in: 0...min(5, length - location), using: &generator)
            let insertCount = Int.random(in: 0...6, using: &generator)
            let insert = String((0..<insertCount).map { _ in alphabet.randomElement(using: &generator)! })
            text.replaceCharacters(in: NSRange(location: location, length: deleteLength), with: insert)
            let inserted = (insert as NSString).length
            index.applyEdit(
                editedRange: NSRange(location: location, length: inserted), changeInLength: inserted - deleteLength, newText: text)
            XCTAssertEqual(index, LineIndex(text: text), "step \(step)")
            if index != LineIndex(text: text) { break }
        }
    }

    func testLargeChunkedNewlineScan() {
        let line = String(repeating: "x", count: 99) + "\n"
        let text = String(repeating: line, count: 2000) as NSString  // 200k units, crosses chunk boundaries
        let index = LineIndex(text: text)
        XCTAssertEqual(index.lineCount, 2001)
        XCTAssertEqual(index.lineColumn(at: 150_050), LineColumn(line: 1501, column: 51))
    }

    func testStatistics() {
        XCTAssertEqual(TextStatistics.characterCount(of: "שלום 😀"), 6)
        XCTAssertEqual(TextStatistics.characterCount(of: "e\u{0301}"), 1, "combining sequence counts once")
        XCTAssertEqual(TextStatistics.characterCount(of: ""), 0)
        XCTAssertEqual(TextStatistics.characterCount(of: "abcdef", range: NSRange(location: 1, length: 3)), 3)
        let huge = String(repeating: "a", count: TextStatistics.exactLimit + 1) as NSString
        XCTAssertEqual(TextStatistics.characterCount(of: huge), TextStatistics.exactLimit + 1)
        let en = Locale(identifier: "en_US")
        XCTAssertEqual(TextStatistics.characterCountLabel(total: 1234, selected: 0, locale: en), "1,234 characters")
        XCTAssertEqual(TextStatistics.characterCountLabel(total: 1, selected: 0, locale: en), "1 character")
        XCTAssertEqual(TextStatistics.characterCountLabel(total: 1234, selected: 12, locale: en), "12 of 1,234 characters")
    }
}

/// Deterministic random numbers for reproducible fuzz tests.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
