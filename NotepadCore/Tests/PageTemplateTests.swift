import XCTest

@testable import NotepadCore

final class PageTemplateTests: XCTestCase {
    private let date = Date(timeIntervalSince1970: 1_797_700_000)  // 2026-12-19 17:06:40 UTC
    private let utc = TimeZone(identifier: "UTC")!
    private let us = Locale(identifier: "en_US")

    private func expand(_ template: String) -> PageTemplate.Parts {
        PageTemplate.expand(template, fileName: "notes.txt", page: 3, date: date, locale: us, timeZone: utc)
    }

    func testDefaults() {
        XCTAssertEqual(expand(PageTemplate.defaultHeader), PageTemplate.Parts(center: "notes.txt"))
        XCTAssertEqual(expand(PageTemplate.defaultFooter), PageTemplate.Parts(center: "Page 3"))
    }

    func testAlignmentCodes() {
        XCTAssertEqual(expand("&l&f&c-&p-&rPrinted"), PageTemplate.Parts(left: "notes.txt", center: "-3-", right: "Printed"))
        XCTAssertEqual(expand("&R&P"), PageTemplate.Parts(right: "3"), "codes are not case sensitive")
    }

    func testDateTimeAndEscapes() {
        XCTAssertEqual(expand("&d").center, "12/19/26")
        XCTAssertEqual(expand("&t").center.replacingOccurrences(of: "\u{202F}", with: " "), "5:06 PM")
        XCTAssertEqual(expand("A && B").center, "A & B")
        XCTAssertEqual(expand("&x 50%&").center, "&x 50%&", "unknown codes and a trailing & are kept")
        XCTAssertTrue(expand("").isEmpty)
    }

    func testHebrewFileName() {
        XCTAssertEqual(PageTemplate.expand("&f", fileName: "מסמך.txt", page: 1).center, "מסמך.txt")
    }
}
