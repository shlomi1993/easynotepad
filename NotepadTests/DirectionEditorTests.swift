import AppKit
import NotepadCore
import XCTest

@testable import Notepad

/// Writing direction in a real TextKit 2 text view.
final class DirectionEditorTests: XCTestCase {
    // MARK: TextKit 2

    func testEditorUsesTextKit2AndNeverFallsBack() {
        let h = TabHarness(text: "שלום\nhello")
        XCTAssertNotNil(h.textView.textLayoutManager)
        h.tab.setDirection(.rightToLeft)
        h.type("abc")
        h.tab.setZoom(Zoom(percent: 150))
        h.tab.applyWordWrap(false)
        h.tab.applyWordWrap(true)
        _ = h.rect(ofCharacterAt: 0)
        XCTAssertFalse(h.textView.didFallBackToTextKit1, "something touched layoutManager")
        XCTAssertNotNil(h.textView.textLayoutManager)
    }

    // MARK: Document mode

    func testSetDirectionStylesEveryParagraph() {
        let h = TabHarness(text: "first\nשני\n\n123\nlast")
        for direction in [WritingDirection.rightToLeft, .leftToRight, .rightToLeft] {
            h.tab.setDirection(direction)
            let styles = h.paragraphStyles()
            XCTAssertEqual(styles.count, 5)
            for style in styles {
                XCTAssertEqual(style.direction, direction.nsWritingDirection, "paragraph \(style.range)")
                XCTAssertEqual(style.alignment, .natural, "alignment follows direction")
            }
            XCTAssertEqual(
                (h.textView.typingAttributes[.paragraphStyle] as? NSParagraphStyle)?.baseWritingDirection, direction.nsWritingDirection)
            XCTAssertEqual(h.textView.defaultParagraphStyle?.baseWritingDirection, direction.nsWritingDirection)
            XCTAssertEqual(h.textView.baseWritingDirection, direction.nsWritingDirection)
            XCTAssertEqual(h.tab.direction, direction)
        }
    }

    func testCommandsFromEveryPathReachTheTab() {
        let h = TabHarness(text: "abc")
        h.tab.apply(.set(.rightToLeft))
        XCTAssertEqual(h.tab.direction, .rightToLeft)
        h.tab.apply(.toggle)
        XCTAssertEqual(h.tab.direction, .leftToRight)
        h.textView.toggleReadingOrder(nil)  // context menu
        XCTAssertEqual(h.tab.direction, .rightToLeft)
        h.tab.apply(.set(.rightToLeft))  // idempotent
        XCTAssertEqual(h.tab.direction, .rightToLeft)
    }

    func testDirectionChangeIsNotAnEditAndNotUndoable() {
        let h = TabHarness(text: "abc")
        h.tab.setDirection(.rightToLeft)
        XCTAssertFalse(h.tab.isDirty)
        XCTAssertFalse(h.tab.undoManager.canUndo)
    }

    func testTypingKeepsDirection() {
        let h = TabHarness(text: "", direction: .rightToLeft)
        h.type("שלום")
        h.type("\n")
        h.type("hello")
        h.type("\n\n")
        h.select(0)
        h.type("x\n")
        for style in h.paragraphStyles() {
            XCTAssertEqual(style.direction, .rightToLeft, "paragraph \(style.range)")
        }
    }

    func testPastedMultilineTextGetsDocumentDirection() {
        let h = TabHarness(text: "abc", direction: .rightToLeft)
        h.select(3)
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("NotepadTests.\(UUID().uuidString)"))
        pasteboard.clearContents()
        pasteboard.setString("\nשורה\nline", forType: .string)
        XCTAssertTrue(h.textView.readSelection(from: pasteboard, type: .string))
        XCTAssertEqual(h.string as String, "abc\nשורה\nline")
        XCTAssertTrue(h.paragraphStyles().allSatisfy { $0.direction == .rightToLeft })
    }

    func testNewTabUsesDefaultDirectionPreference() {
        let suite = "NotepadTests.default.\(UUID().uuidString)"
        let prefs = Preferences(defaults: UserDefaults(suiteName: suite)!)
        prefs.defaultDirection = .rightToLeft
        let tab = TabModel(preferences: prefs)
        XCTAssertEqual(tab.direction, .rightToLeft)
        XCTAssertEqual((tab.textView.typingAttributes[.paragraphStyle] as? NSParagraphStyle)?.baseWritingDirection, .rightToLeft)
    }

    // MARK: Auto mode

    func testAutoModeResolvesEachParagraph() {
        let text = "Hello\nשלום\n\n123\n(שלום) world\n... hi\n\u{200F}abc"
        let h = TabHarness(text: text, direction: .rightToLeft, mode: .autoPerParagraph)
        let directions = h.paragraphStyles().map(\.direction)
        XCTAssertEqual(directions, [.leftToRight, .rightToLeft, .rightToLeft, .rightToLeft, .rightToLeft, .leftToRight, .rightToLeft])
        h.tab.setDirection(.leftToRight)
        // Paragraphs without strong characters follow the document direction.
        XCTAssertEqual(
            h.paragraphStyles().map(\.direction),
            [.leftToRight, .rightToLeft, .leftToRight, .leftToRight, .rightToLeft, .leftToRight, .rightToLeft])
    }

    func testAutoModeUpdatesAsYouType() {
        let h = TabHarness(text: "", direction: .leftToRight, mode: .autoPerParagraph)
        h.type("123 ")
        XCTAssertEqual(h.paragraphStyles().first?.direction, .leftToRight)
        h.type("שלום")
        XCTAssertEqual(h.paragraphStyles().first?.direction, .rightToLeft, "first strong character is Hebrew")
        h.type("\nabc")
        XCTAssertEqual(h.paragraphStyles().map(\.direction), [.rightToLeft, .leftToRight])
        h.select(4)
        h.type("x")  // now "123 xשלום": first strong is Latin
        XCTAssertEqual(h.paragraphStyles().first?.direction, .leftToRight)
        h.tab.updateStatus()
    }

    func testSwitchingModesRestyles() {
        let h = TabHarness(text: "hello\nשלום", direction: .leftToRight, mode: .document)
        XCTAssertEqual(h.paragraphStyles().map(\.direction), [.leftToRight, .leftToRight])
        h.preferences.directionMode = .autoPerParagraph
        h.wait { h.paragraphStyles().map(\.direction) == [.leftToRight, .rightToLeft] }
        XCTAssertEqual(h.paragraphStyles().map(\.direction), [.leftToRight, .rightToLeft])
        h.preferences.directionMode = .document
        h.wait { h.paragraphStyles().map(\.direction) == [.leftToRight, .leftToRight] }
        XCTAssertEqual(h.paragraphStyles().map(\.direction), [.leftToRight, .leftToRight])
    }

    func testStatusReportsParagraphDirectionAtCaret() {
        let h = TabHarness(text: "hello\nשלום", direction: .leftToRight, mode: .autoPerParagraph)
        h.select(7)
        h.tab.updateStatus()
        XCTAssertEqual(h.tab.status.paragraphDirection, .rightToLeft)
        h.select(1)
        h.tab.updateStatus()
        XCTAssertEqual(h.tab.status.paragraphDirection, .leftToRight)
    }

    // MARK: Layout: alignment and flow

    func testRTLParagraphSitsOnTheRightAndFlowsRightToLeft() throws {
        let h = TabHarness(text: "שלום", direction: .rightToLeft)
        let first = try XCTUnwrap(h.rect(ofCharacterAt: 0))
        let last = try XCTUnwrap(h.rect(ofCharacterAt: 3))
        XCTAssertGreaterThan(first.minX, last.minX, "first Hebrew letter is rightmost")
        XCTAssertGreaterThan(first.maxX, h.containerWidth * 0.8, "right-aligned")
    }

    func testLTRParagraphSitsOnTheLeft() throws {
        let h = TabHarness(text: "שלום", direction: .leftToRight)
        let first = try XCTUnwrap(h.rect(ofCharacterAt: 0))
        let last = try XCTUnwrap(h.rect(ofCharacterAt: 3))
        XCTAssertGreaterThan(first.minX, last.minX, "Hebrew still flows right to left inside the run")
        XCTAssertLessThan(last.minX, h.containerWidth * 0.2, "left-aligned")
    }

    func testDirectionChangeMovesTextImmediately() throws {
        let h = TabHarness(text: "hello", direction: .leftToRight)
        let before = try XCTUnwrap(h.rect(ofCharacterAt: 0))
        h.tab.setDirection(.rightToLeft)
        h.layout()
        let after = try XCTUnwrap(h.rect(ofCharacterAt: 0))
        XCTAssertGreaterThan(after.minX, before.minX + h.containerWidth * 0.5, "the paragraph moved to the right edge")
    }

    func testNeutralsResolveToParagraphDirection() throws {
        // "abc!" in an RTL paragraph: the "!" is neutral at the end and takes
        // the paragraph direction, so it is drawn left of "abc".
        let h = TabHarness(text: "abc!", direction: .rightToLeft)
        let a = try XCTUnwrap(h.rect(ofCharacterAt: 0))
        let bang = try XCTUnwrap(h.rect(ofCharacterAt: 3))
        XCTAssertLessThan(bang.minX, a.minX)
        // In an LTR paragraph it stays to the right.
        h.tab.setDirection(.leftToRight)
        h.layout()
        XCTAssertGreaterThan(try XCTUnwrap(h.rect(ofCharacterAt: 3)).minX, try XCTUnwrap(h.rect(ofCharacterAt: 0)).minX)
    }

    func testNumbersInsideHebrewKeepLeftToRightOrder() throws {
        let text = "יש 12 תפוחים"
        let h = TabHarness(text: text, direction: .rightToLeft)
        let one = try XCTUnwrap(h.rect(ofCharacterAt: 3))
        let two = try XCTUnwrap(h.rect(ofCharacterAt: 4))
        XCTAssertLessThan(one.minX, two.minX, "digits read left to right inside RTL text")
        let yod = try XCTUnwrap(h.rect(ofCharacterAt: 0))
        XCTAssertGreaterThan(yod.minX, two.minX, "Hebrew before the number is to its right")
    }

    func testRLMMakesTrailingPunctuationFollowHebrew() throws {
        // In an LTR paragraph, "שלום!" puts "!" right of the Hebrew; an RLM
        // after the "!" ties it to the Hebrew run, drawing it on the left.
        let h = TabHarness(text: "x שלום!\u{200F}", direction: .leftToRight)
        let bang = try XCTUnwrap(h.rect(ofCharacterAt: 6))
        let shin = try XCTUnwrap(h.rect(ofCharacterAt: 2))
        XCTAssertLessThan(bang.minX, shin.minX)
    }

    func testCorpusLaysOutOnTheCorrectSideInBothDirections() throws {
        for string in BidiCorpus.strings where !string.isEmpty {
            for direction in WritingDirection.allCases {
                let h = TabHarness(text: string, direction: direction)
                XCTAssertEqual(h.string as String, string, "text unchanged")
                XCTAssertTrue(h.paragraphStyles().allSatisfy { $0.direction == direction.nsWritingDirection })
                var union = NSRect.null
                for offset in 0..<h.string.length {
                    if let rect = h.rect(ofCharacterAt: offset), rect.width > 0 { union = union.union(rect) }
                }
                guard !union.isNull else { continue }
                if direction == .rightToLeft {
                    XCTAssertGreaterThan(union.maxX, h.containerWidth * 0.75, "\(string) right-aligned")
                } else {
                    XCTAssertLessThan(union.minX, h.containerWidth * 0.25, "\(string) left-aligned")
                }
            }
        }
    }

    // MARK: Caret, selection, deletion

    func testArrowKeysMoveVisuallyInRTLParagraph() {
        let h = TabHarness(text: "שלום", direction: .rightToLeft)
        h.select(0)
        h.textView.moveLeft(nil)
        XCTAssertEqual(h.caret, 1, "Left moves forward in right-to-left text")
        h.textView.moveRight(nil)
        XCTAssertEqual(h.caret, 0)
    }

    func testArrowKeysMoveVisuallyInLTRParagraph() {
        let h = TabHarness(text: "hello", direction: .leftToRight)
        h.select(0)
        h.textView.moveRight(nil)
        XCTAssertEqual(h.caret, 1)
    }

    func testLogicalMovementIgnoresDirection() {
        let h = TabHarness(text: "abc שלום def", direction: .rightToLeft)
        h.select(0)
        for expected in 1...h.string.length {
            h.textView.moveForward(nil)
            XCTAssertEqual(h.caret, expected)
        }
    }

    func testArrowKeysReachEveryPositionAcrossDirectionBoundaries() {
        // TextKit 2's own visual movement skips the Hebrew run here; the
        // editor's logical movement must not.
        for direction in WritingDirection.allCases {
            let h = TabHarness(text: "abc שלום 123 def (ש) x", direction: direction)
            let length = h.string.length
            h.select(0)
            var trail = [h.caret]
            for _ in 0..<length {
                if direction == .leftToRight { h.textView.moveRight(nil) } else { h.textView.moveLeft(nil) }
                trail.append(h.caret)
            }
            XCTAssertEqual(trail, Array(0...length), "\(direction): the forward arrow visits every offset in order")
            for _ in 0..<length {
                if direction == .leftToRight { h.textView.moveLeft(nil) } else { h.textView.moveRight(nil) }
            }
            XCTAssertEqual(h.caret, 0, "\(direction): the backward arrow returns to the start")
        }
    }

    func testArrowMeaningFollowsParagraphDirectionInAutoMode() {
        let h = TabHarness(text: "hello\nשלום", direction: .leftToRight, mode: .autoPerParagraph)
        h.select(7)  // inside the Hebrew paragraph
        h.textView.moveLeft(nil)
        XCTAssertEqual(h.caret, 8, "Left moves forward in an RTL paragraph")
        h.select(2)  // inside the English paragraph
        h.textView.moveLeft(nil)
        XCTAssertEqual(h.caret, 1, "Left moves backward in an LTR paragraph")
    }

    func testWordAndLineEndMovementFollowDirection() {
        let h = TabHarness(text: "שלום עולם", direction: .rightToLeft)
        h.select(0)
        h.textView.moveWordLeft(nil)
        XCTAssertEqual(h.caret, 4, "word-left moves to the end of the first Hebrew word")
        h.textView.moveToLeftEndOfLine(nil)
        XCTAssertEqual(h.caret, 9, "the left end of an RTL line is its logical end")
        h.textView.moveToRightEndOfLine(nil)
        XCTAssertEqual(h.caret, 0)
        h.textView.moveToLeftEndOfLineAndModifySelection(nil)
        XCTAssertEqual(h.textView.selectedRange(), NSRange(location: 0, length: 9))
    }

    func testShiftArrowSelectsContiguouslyAcrossBoundary() {
        let h = TabHarness(text: "abc שלום def", direction: .leftToRight)
        h.select(2)
        for _ in 0..<5 { h.textView.moveRightAndModifySelection(nil) }
        XCTAssertEqual(h.textView.selectedRange(), NSRange(location: 2, length: 5))
        XCTAssertEqual(h.string.substring(with: h.textView.selectedRange()), "c שלו")
        for _ in 0..<2 { h.textView.moveLeftAndModifySelection(nil) }
        XCTAssertEqual(h.textView.selectedRange(), NSRange(location: 2, length: 3))
        h.textView.moveWordRightAndModifySelection(nil)
        XCTAssertEqual(h.textView.selectedRange(), NSRange(location: 2, length: 6), "extends to the end of the Hebrew word")
    }

    func testWordMovementAcrossMixedText() {
        let h = TabHarness(text: "abc שלום 123 def", direction: .leftToRight)
        h.select(0)
        var stops: [Int] = []
        for _ in 0..<5 {
            h.textView.moveWordRight(nil)
            stops.append(h.caret)
        }
        XCTAssertEqual(stops, [3, 8, 12, 16, 16])
        for _ in 0..<4 { h.textView.moveWordLeft(nil) }
        XCTAssertEqual(h.caret, 0)
    }

    func testBackspaceDeletesNiqqudMarkAlone() {
        let h = TabHarness(text: "ש\u{05B8}", direction: .rightToLeft)
        h.select(2)
        h.textView.deleteBackward(nil)
        XCTAssertEqual(h.string as String, "ש")
    }

    func testShiftArrowInRTLParagraph() {
        let h = TabHarness(text: "שלום abc", direction: .rightToLeft)
        h.select(0)
        for _ in 0..<3 { h.textView.moveLeftAndModifySelection(nil) }
        XCTAssertEqual(h.textView.selectedRange(), NSRange(location: 0, length: 3))
        h.textView.moveRightAndModifySelection(nil)
        XCTAssertEqual(h.textView.selectedRange(), NSRange(location: 0, length: 2))
        h.textView.moveWordLeftAndModifySelection(nil)
        XCTAssertEqual(h.textView.selectedRange().location, 0)
        h.select(5)
        h.textView.moveWordRight(nil)
        XCTAssertLessThan(h.caret, 5)
    }

    func testSelectWordInHebrew() {
        let h = TabHarness(text: "abc שלום def", direction: .rightToLeft)
        h.select(5)
        h.textView.selectWord(nil)
        XCTAssertEqual(h.string.substring(with: h.textView.selectedRange()), "שלום")
    }

    func testDeleteBackwardIsLogicalAtBoundary() {
        // Hosted tests have no event loop, so all edits of one test share an
        // undo group: each harness checks a single edit and its undo.
        let h = TabHarness(text: "abc אבג", direction: .leftToRight)
        h.select(5)  // after א
        h.textView.deleteBackward(nil)
        XCTAssertEqual(h.string as String, "abc בג")
        XCTAssertEqual(h.caret, 4)
        XCTAssertTrue(h.tab.isDirty)
        h.tab.undoManager.undo()
        XCTAssertEqual(h.string as String, "abc אבג")
    }

    func testDeleteForwardIsLogicalAtBoundary() {
        let h = TabHarness(text: "abc אבג", direction: .rightToLeft)
        h.select(4)  // between the space and א
        h.textView.deleteForward(nil)
        XCTAssertEqual(h.string as String, "abc בג")
        XCTAssertEqual(h.caret, 4)
        h.tab.undoManager.undo()
        XCTAssertEqual(h.string as String, "abc אבג")
    }

    func testDeleteWordBackwardInRTL() {
        let h = TabHarness(text: "שלום עולם", direction: .rightToLeft)
        h.select(9)
        h.textView.deleteWordBackward(nil)
        XCTAssertEqual(h.string as String, "שלום ")
    }

    // MARK: Control characters

    func testInsertEveryControlCharacterFromMenu() {
        let h = TabHarness(text: "ab", direction: .rightToLeft)
        for character in UnicodeControlCharacter.allCases {
            h.select(1)
            let item = NSMenuItem()
            item.representedObject = character.rawValue
            h.textView.insertControlCharacter(item)
            XCTAssertEqual(h.string.substring(with: NSRange(location: 1, length: 1)), character.character, character.abbreviation)
            XCTAssertEqual(h.caret, 2)
            h.tab.setText("ab")
        }
    }

    func testContextMenuOffersReadingOrderAndControlCharacters() throws {
        let h = TabHarness(text: "abc", direction: .rightToLeft)
        let event = try XCTUnwrap(
            NSEvent.mouseEvent(
                with: .rightMouseDown, location: NSPoint(x: 10, y: 10), modifierFlags: [], timestamp: 0,
                windowNumber: h.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        let menu = try XCTUnwrap(h.textView.menu(for: event))
        let readingOrder = try XCTUnwrap(menu.items.first { $0.title == "Right-to-left reading order" })
        XCTAssertEqual(readingOrder.state, .on)
        let insert = try XCTUnwrap(menu.items.first { $0.title == "Insert Unicode control character" })
        XCTAssertEqual(insert.submenu?.items.filter { !$0.isSeparatorItem }.count, UnicodeControlCharacter.allCases.count)
    }

    // MARK: Fonts

    func testDefaultFontRendersHebrewWithFixedPitchFallback() {
        let font = EditorFont.font(name: nil, size: 13)
        XCTAssertTrue(font.isFixedPitch || font.fontName.contains("Mono"))
        let renderer = EditorFont.hebrewRenderingFontName(for: font)
        XCTAssertEqual(renderer, "CourierNewPSMT", "Hebrew uses Courier New, a fixed-pitch face, not a proportional fallback")
        XCTAssertTrue(EditorFont.coversHebrew(NSFont(name: "CourierNewPSMT", size: 13)!))
        XCTAssertFalse(EditorFont.coversHebrew(NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)))
    }

    func testFontWithHebrewIsUnchanged() {
        let courier = NSFont(name: "CourierNewPSMT", size: 12)!
        XCTAssertEqual(EditorFont.withHebrewFallback(courier), courier)
    }

    // MARK: Showing control characters

    func testControlCharacterMarksSitWhereTheCharactersAre() throws {
        let h = TabHarness(text: "abc\u{200F}שלום \u{2067}xyz\u{2069} end", direction: .leftToRight)
        h.preferences.showControlCharacters = true
        XCTAssertTrue(h.textView.showsControlCharacters)
        h.layout()
        let marks = h.textView.controlCharacterMarks()
        XCTAssertEqual(marks.map(\.character), [.rightToLeftMark, .rightToLeftIsolate, .popDirectionalIsolate])
        // RLM is a strong right-to-left character, so it opens the Hebrew run
        // and is drawn at the run's right end, after "שלום" in reading order.
        let shin = try XCTUnwrap(h.rect(ofCharacterAt: 4)).offsetBy(dx: h.textView.textContainerOrigin.x, dy: 0)
        XCTAssertEqual(marks[0].frame.minX, shin.maxX, accuracy: 1, "the RLM mark is at the start of the Hebrew run")
        // The isolate sits after the space, before "xyz"; PDI after "xyz".
        let x = try XCTUnwrap(h.rect(ofCharacterAt: 10)).offsetBy(dx: h.textView.textContainerOrigin.x, dy: 0)
        let z = try XCTUnwrap(h.rect(ofCharacterAt: 12)).offsetBy(dx: h.textView.textContainerOrigin.x, dy: 0)
        XCTAssertLessThanOrEqual(abs(marks[1].frame.minX - x.minX), 1)
        XCTAssertLessThanOrEqual(abs(marks[2].frame.minX - z.maxX), 1)
        for mark in marks { XCTAssertGreaterThan(mark.frame.height, 0) }
        h.preferences.showControlCharacters = false
        XCTAssertFalse(h.textView.showsControlCharacters)
    }

    func testControlCharacterMarksAreDrawnOnlyWhenShown() throws {
        let h = TabHarness(text: "a\u{200E}b\u{200F}c\u{202B}d\u{202C}e\u{2068}f\u{200D}g", direction: .leftToRight)
        func orangePixels() -> Int {
            h.layout()
            let view = h.textView
            let rect = NSRect(x: 0, y: 0, width: 200, height: 40)
            guard let bitmap = view.bitmapImageRepForCachingDisplay(in: rect) else { return 0 }
            view.cacheDisplay(in: rect, to: bitmap)
            var count = 0
            for x in 0..<bitmap.pixelsWide {
                for y in 0..<bitmap.pixelsHigh {
                    guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                    if color.redComponent > 0.8, color.greenComponent > 0.4, color.greenComponent < 0.75, color.blueComponent < 0.3 {
                        count += 1
                    }
                }
            }
            return count
        }
        XCTAssertEqual(orangePixels(), 0)
        h.preferences.showControlCharacters = true
        XCTAssertGreaterThan(orangePixels(), 20)
    }
}
