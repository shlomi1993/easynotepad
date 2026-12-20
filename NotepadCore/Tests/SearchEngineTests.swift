import XCTest

@testable import NotepadCore

final class SearchEngineTests: XCTestCase {
    private func engine(_ pattern: String, _ options: SearchOptions = SearchOptions()) -> SearchEngine {
        try! SearchEngine(pattern: pattern, options: options)
    }

    private func r(_ location: Int, _ length: Int) -> NSRange { NSRange(location: location, length: length) }

    func testEmptyPatternThrows() {
        XCTAssertThrowsError(try SearchEngine(pattern: "", options: SearchOptions())) {
            XCTAssertEqual($0 as? SearchError, .emptyPattern)
        }
        XCTAssertNotNil(SearchError.emptyPattern.errorDescription)
    }

    func testInvalidRegexThrows() {
        XCTAssertThrowsError(try SearchEngine(pattern: "(", options: SearchOptions(useRegex: true))) { error in
            guard case SearchError.invalidRegex = error else { return XCTFail("\(error)") }
            XCTAssertNotNil((error as? LocalizedError)?.errorDescription)
        }
    }

    func testFindNextCaseInsensitiveByDefault() {
        let text = "Notepad notepad NOTEPAD" as NSString
        let e = engine("notepad")
        XCTAssertEqual(e.find(in: text, from: r(0, 0), direction: .forward), SearchMatch(range: r(0, 7), wrapped: false))
        XCTAssertEqual(e.find(in: text, from: r(0, 7), direction: .forward)?.range, r(8, 7))
        XCTAssertEqual(e.find(in: text, from: r(8, 7), direction: .forward)?.range, r(16, 7))
    }

    func testMatchCase() {
        let text = "Notepad notepad NOTEPAD" as NSString
        let e = engine("notepad", SearchOptions(matchCase: true))
        XCTAssertEqual(e.find(in: text, from: r(0, 0), direction: .forward)?.range, r(8, 7))
        XCTAssertEqual(e.countMatches(in: text), 1)
    }

    func testWrapAround() {
        let text = "one two one" as NSString
        let e = engine("one")
        XCTAssertEqual(e.find(in: text, from: r(8, 3), direction: .forward), SearchMatch(range: r(0, 3), wrapped: true))
        let noWrap = engine("one", SearchOptions(wrapAround: false))
        XCTAssertNil(noWrap.find(in: text, from: r(8, 3), direction: .forward))
    }

    func testFindPrevious() {
        let text = "one two one two" as NSString
        let e = engine("two")
        XCTAssertEqual(e.find(in: text, from: r(12, 3), direction: .backward), SearchMatch(range: r(4, 3), wrapped: false))
        XCTAssertEqual(e.find(in: text, from: r(4, 3), direction: .backward), SearchMatch(range: r(12, 3), wrapped: true))
        XCTAssertNil(engine("two", SearchOptions(wrapAround: false)).find(in: text, from: r(4, 3), direction: .backward))
        let regex = engine("t\\w+", SearchOptions(useRegex: true))
        XCTAssertEqual(regex.find(in: text, from: r(15, 0), direction: .backward)?.range, r(12, 3))
    }

    func testOnlyMatchWrapsToItself() {
        let text = "abc xyz" as NSString
        let e = engine("xyz")
        XCTAssertEqual(e.find(in: text, from: r(4, 3), direction: .forward), SearchMatch(range: r(4, 3), wrapped: true))
        XCTAssertEqual(e.find(in: text, from: r(4, 3), direction: .backward), SearchMatch(range: r(4, 3), wrapped: true))
    }

    func testNoMatch() {
        let text = "abc" as NSString
        XCTAssertNil(engine("zzz").find(in: text, from: r(0, 0), direction: .forward))
        XCTAssertNil(engine("zzz").find(in: text, from: r(0, 0), direction: .backward))
        XCTAssertEqual(engine("zzz").allMatches(in: text), [])
        XCTAssertNil(engine("a").find(in: "" as NSString, from: r(0, 0), direction: .forward))
    }

    func testWholeWord() {
        let text = "cat concatenate cat_s cat. (cat)" as NSString
        let e = engine("cat", SearchOptions(wholeWord: true))
        XCTAssertEqual(e.allMatches(in: text), [r(0, 3), r(22, 3), r(28, 3)])
    }

    /// Word boundaries look past the searched range: the caret's position
    /// must not turn part of a word into a whole-word match.
    func testWholeWordAtSearchRangeEdges() {
        let e = engine("cat", SearchOptions(wholeWord: true))
        // Find Previous from inside "category" must not stop at its "cat".
        XCTAssertEqual(e.find(in: "category cat" as NSString, from: r(3, 0), direction: .backward)?.range, r(9, 3))
        // Find Next from inside "concat" must skip the "cat" that ends it.
        XCTAssertEqual(e.find(in: "concat cat" as NSString, from: r(3, 0), direction: .forward)?.range, r(7, 3))
        // A selection inside a longer word is not a match to replace.
        XCTAssertNil(e.replacement(forSelection: r(0, 3), in: "category", template: "dog"))
    }

    func testRegexWordBoundaryAtSearchRangeEdges() {
        let e = engine("\\bcat\\b", SearchOptions(useRegex: true))
        XCTAssertEqual(e.find(in: "concat cat" as NSString, from: r(3, 0), direction: .forward)?.range, r(7, 3))
        XCTAssertEqual(e.find(in: "category cat" as NSString, from: r(3, 0), direction: .backward)?.range, r(9, 3))
    }

    func testWholeWordWithPunctuationPattern() {
        let text = "c++ and c++11 and xc++" as NSString
        let e = engine("c++", SearchOptions(wholeWord: true))
        XCTAssertEqual(e.allMatches(in: text), [r(0, 3)])
    }

    func testWholeWordHebrew() {
        let text = "שלום ושלום שלום." as NSString
        let e = engine("שלום", SearchOptions(wholeWord: true))
        XCTAssertEqual(e.allMatches(in: text), [r(0, 4), r(11, 4)])
    }

    func testHebrewWithNiqqudIsNotAWholeWordMatchOfBareLetters() {
        let text = "שָׁלוֹם" as NSString
        XCTAssertEqual(engine("של", SearchOptions(wholeWord: true)).allMatches(in: text), [])
    }

    func testRegexWithGroupsAndReplace() {
        let text = "2026-12-19 and 1999-01-02" as NSString
        let e = engine("(\\d{4})-(\\d{2})-(\\d{2})", SearchOptions(useRegex: true))
        XCTAssertEqual(e.countMatches(in: text), 2)
        let result = e.replaceAll(in: text, template: "$3/$2/$1")
        XCTAssertEqual(result.text, "19/12/2026 and 02/01/1999")
        XCTAssertEqual(result.count, 2)
    }

    func testRegexAnchorsMatchLines() {
        let text = "alpha\nbeta\ngamma" as NSString
        let e = engine("^\\w", SearchOptions(useRegex: true))
        XCTAssertEqual(e.allMatches(in: text), [r(0, 1), r(6, 1), r(11, 1)])
    }

    func testRegexEscapesInReplacement() {
        let text = "a,b,c" as NSString
        let e = engine(",", SearchOptions(useRegex: true))
        XCTAssertEqual(e.replaceAll(in: text, template: "\\n").text, "a\nb\nc")
        XCTAssertEqual(e.replaceAll(in: text, template: "\\t").text, "a\tb\tc")
        XCTAssertEqual(e.replaceAll(in: text, template: "\\r").text, "a\rb\rc")
        XCTAssertEqual(e.replaceAll(in: text, template: "\\$1").text, "a$1b$1c")
        XCTAssertEqual(e.replaceAll(in: text, template: "\\\\").text, "a\\b\\c")
        XCTAssertEqual(e.replaceAll(in: text, template: "x\\").text, "ax\\bx\\c")
    }

    func testLiteralReplacementIsNotATemplate() {
        let text = "price: X" as NSString
        let e = engine("X")
        XCTAssertEqual(e.replaceAll(in: text, template: "$1 \\n").text, "price: $1 \\n")
        let ww = engine("X", SearchOptions(wholeWord: true))
        XCTAssertEqual(ww.replaceAll(in: text, template: "$1").text, "price: $1")
    }

    func testLiteralRegexCharactersAreEscaped() {
        let text = "a.b axb (x) [y]" as NSString
        XCTAssertEqual(engine("a.b").allMatches(in: text), [r(0, 3)])
        XCTAssertEqual(engine("(x)", SearchOptions(wholeWord: true)).allMatches(in: text), [r(8, 3)])
    }

    func testReplaceAllLiteral() {
        let text = "שלום world שלום" as NSString
        let result = engine("שלום").replaceAll(in: text, template: "hello")
        XCTAssertEqual(result.text, "hello world hello")
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(engine("zzz").replaceAll(in: text, template: "x").count, 0)
    }

    func testReplaceAllCaseInsensitiveLiteral() {
        let result = engine("ab").replaceAll(in: "AB ab Ab" as NSString, template: "x")
        XCTAssertEqual(result.text, "x x x")
    }

    func testReplacementForSelection() {
        let text = "foo bar foo" as NSString
        let e = engine("foo")
        XCTAssertEqual(e.replacement(forSelection: r(0, 3), in: text, template: "baz"), "baz")
        XCTAssertNil(e.replacement(forSelection: r(4, 3), in: text, template: "baz"))
        XCTAssertNil(e.replacement(forSelection: r(0, 2), in: text, template: "baz"))
        XCTAssertNil(e.replacement(forSelection: r(NSNotFound, 0), in: text, template: "baz"))
        let regex = engine("f(o+)", SearchOptions(useRegex: true))
        XCTAssertEqual(regex.replacement(forSelection: r(8, 3), in: text, template: "[$1]"), "[oo]")
        XCTAssertNil(regex.replacement(forSelection: r(7, 4), in: text, template: "[$1]"))
    }

    func testUnicodeCaseFolding() {
        let text = "STRASSE straße ΣΊΣΥΦΟΣ σίσυφος" as NSString
        XCTAssertEqual(engine("σίσυφος").allMatches(in: text).count, 2)
    }

    func testEmojiAndSurrogates() {
        let text = "a😀b😀c" as NSString
        let e = engine("😀")
        XCTAssertEqual(e.allMatches(in: text), [r(1, 2), r(4, 2)])
        XCTAssertEqual(e.find(in: text, from: r(1, 2), direction: .forward)?.range, r(4, 2))
    }

    func testEmptyRegexMatchAdvances() {
        let text = "ab\ncd" as NSString
        let e = engine("^", SearchOptions(useRegex: true))
        XCTAssertEqual(e.find(in: text, from: r(0, 0), direction: .forward)?.range, r(3, 0))
        XCTAssertEqual(e.find(in: text, from: r(3, 0), direction: .forward), SearchMatch(range: r(0, 0), wrapped: true))
    }

    func testAllMatchesLimit() {
        let text = String(repeating: "x ", count: 100) as NSString
        XCTAssertEqual(engine("x").allMatches(in: text, limit: 5).count, 5)
        XCTAssertEqual(engine("x", SearchOptions(useRegex: true)).allMatches(in: text, limit: 5).count, 5)
        XCTAssertEqual(engine("x").countMatches(in: text), 100)
    }

    func testSelectionBeyondEndIsClamped() {
        let text = "abc abc" as NSString
        XCTAssertEqual(engine("abc").find(in: text, from: r(50, 10), direction: .forward)?.range, r(0, 3))
    }

    func testFindInLargeTextIsFast() {
        let chunk = String(repeating: "lorem ipsum dolor sit amet שלום עולם ", count: 1000)
        let text = (String(repeating: chunk, count: 50) + "NEEDLE") as NSString  // about 1.8M UTF-16 units
        let e = engine("needle")
        measure {
            XCTAssertEqual(e.find(in: text, from: r(0, 0), direction: .forward)?.range.length, 6)
        }
    }
}
