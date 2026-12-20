import XCTest

@testable import NotepadCore

/// Drives the detector with event scripts and collects what fires.
private struct Script {
    var detector: DirectionChordDetector
    var time: TimeInterval = 100
    var fired: [WritingDirection] = []

    init(_ matching: ChordMatching = .windowsCompatible) {
        detector = DirectionChordDetector(configuration: .init(matching: matching))
    }

    /// Sets the held modifiers after `after` seconds.
    mutating func hold(_ keys: ModifierKeys, after: TimeInterval = 0.05) {
        time += after
        if let direction = detector.handle(.modifiersChanged(keys, at: time)) { fired.append(direction) }
    }

    mutating func key(after: TimeInterval = 0.05) {
        time += after
        if let direction = detector.handle(.keyDown(at: time)) { fired.append(direction) }
    }

    mutating func click() {
        if let direction = detector.handle(.pointerDown) { fired.append(direction) }
    }

    mutating func reset() {
        if let direction = detector.handle(.reset) { fired.append(direction) }
    }

    /// Press a then b, release b then a.
    mutating func tap(_ a: ModifierKeys, _ b: ModifierKeys, gap: TimeInterval = 0.05) {
        hold(a, after: gap)
        hold([a, b], after: gap)
        hold(a, after: gap)
        hold([], after: gap)
    }
}

final class DirectionChordDetectorTests: XCTestCase {
    // MARK: Basic chords

    func testLeftControlLeftShiftSetsLTR() {
        var s = Script()
        s.tap(.leftControl, .leftShift)
        XCTAssertEqual(s.fired, [.leftToRight])
    }

    func testRightControlRightShiftSetsRTL() {
        var s = Script()
        s.tap(.rightControl, .rightShift)
        XCTAssertEqual(s.fired, [.rightToLeft])
    }

    func testShiftFirstThenControlAlsoWorks() {
        var s = Script()
        s.tap(.rightShift, .rightControl)
        XCTAssertEqual(s.fired, [.rightToLeft])
        s.tap(.leftShift, .leftControl)
        XCTAssertEqual(s.fired, [.rightToLeft, .leftToRight])
    }

    func testFiresOnReleaseNotOnPress() {
        var s = Script()
        s.hold(.rightControl)
        s.hold([.rightControl, .rightShift])
        XCTAssertEqual(s.fired, [], "must not fire while the chord is held")
        XCTAssertEqual(s.detector.state, .armed(.rightToLeft, since: s.time))
        s.hold(.rightControl)
        XCTAssertEqual(s.fired, [.rightToLeft], "fires on the first release")
        s.hold([])
        XCTAssertEqual(s.fired, [.rightToLeft], "releasing the second key does not fire again")
        XCTAssertEqual(s.detector.state, .idle)
    }

    func testReleaseOrderDoesNotMatter() {
        var s = Script()
        // Release Control first.
        s.hold(.leftControl)
        s.hold([.leftControl, .leftShift])
        s.hold(.leftShift)
        s.hold([])
        // Release both at once.
        s.hold(.rightShift)
        s.hold([.rightShift, .rightControl])
        s.hold([])
        XCTAssertEqual(s.fired, [.leftToRight, .rightToLeft])
    }

    // MARK: Matching modes and wrong-side pairs

    func testWindowsModeUsesShiftSideWithEitherControl() {
        var s = Script(.windowsCompatible)
        s.tap(.leftControl, .rightShift)  // MacBook keyboard: only a left Control
        s.tap(.rightControl, .leftShift)
        XCTAssertEqual(s.fired, [.rightToLeft, .leftToRight])
    }

    func testSameSideModeIgnoresWrongSidePairs() {
        var s = Script(.sameSideOnly)
        s.tap(.leftControl, .rightShift)
        s.tap(.rightControl, .leftShift)
        XCTAssertEqual(s.fired, [])
        s.tap(.leftControl, .leftShift)
        s.tap(.rightControl, .rightShift)
        XCTAssertEqual(s.fired, [.leftToRight, .rightToLeft])
    }

    func testChordDirectionTable() {
        let windows = DirectionChordDetector(configuration: .init(matching: .windowsCompatible))
        let strict = DirectionChordDetector(configuration: .init(matching: .sameSideOnly))
        let cases: [(ModifierKeys, WritingDirection?, WritingDirection?)] = [
            ([.leftControl, .leftShift], .leftToRight, .leftToRight),
            ([.rightControl, .rightShift], .rightToLeft, .rightToLeft),
            ([.leftControl, .rightShift], .rightToLeft, nil),
            ([.rightControl, .leftShift], .leftToRight, nil),
            ([.leftControl], nil, nil),
            ([.leftShift], nil, nil),
            ([.leftControl, .rightControl, .leftShift], nil, nil),
            ([.leftControl, .leftShift, .rightShift], nil, nil),
            ([.leftControl, .leftShift, .leftOption], nil, nil),
            ([.leftControl, .leftShift, .rightCommand], nil, nil),
            ([.leftControl, .leftShift, .function], nil, nil),
            ([], nil, nil),
        ]
        for (keys, expectedWindows, expectedStrict) in cases {
            XCTAssertEqual(windows.chordDirection(for: keys), expectedWindows, "windows \(keys)")
            XCTAssertEqual(strict.chordDirection(for: keys), expectedStrict, "strict \(keys)")
        }
    }

    // MARK: Cancellation

    func testKeyPressDuringChordCancels() {
        var s = Script()
        s.hold(.leftControl)
        s.hold([.leftControl, .rightShift])
        s.key()  // Ctrl+Shift+→ to select a word
        s.hold(.leftControl)
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testControlShiftZStyleShortcutDoesNotFire() {
        var s = Script()
        s.hold(.leftShift)
        s.hold([.leftShift, .leftControl])
        s.key()
        s.key(after: 0.03)  // auto-repeat
        s.hold(.leftShift)
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testExtraModifierCancels() {
        for extra: ModifierKeys in [.leftOption, .rightOption, .leftCommand, .rightCommand, .function] {
            var s = Script()
            s.hold(.rightControl)
            s.hold([.rightControl, .rightShift])
            s.hold([.rightControl, .rightShift, extra])
            s.hold([.rightControl, .rightShift])
            s.hold([.rightControl])
            s.hold([])
            XCTAssertEqual(s.fired, [], "\(extra) must cancel")
        }
    }

    func testOtherModifierHeldBeforeChordPreventsArming() {
        var s = Script()
        s.hold(.leftCommand)
        s.hold([.leftCommand, .leftControl])
        s.hold([.leftCommand, .leftControl, .leftShift])
        s.hold([.leftControl, .leftShift])  // Command released first
        s.hold([.leftControl])
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testSecondShiftCancels() {
        var s = Script()
        s.hold(.leftControl)
        s.hold([.leftControl, .leftShift])
        s.hold([.leftControl, .leftShift, .rightShift])
        s.hold([.leftControl, .rightShift])
        s.hold([.leftControl])
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testSecondControlCancels() {
        var s = Script()
        s.hold(.leftControl)
        s.hold([.leftControl, .leftShift])
        s.hold([.leftControl, .rightControl, .leftShift])
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testBothControlsBeforeShiftNeverArm() {
        var s = Script()
        s.hold([.leftControl, .rightControl])
        s.hold([.leftControl, .rightControl, .rightShift])
        s.hold([.leftControl, .rightShift])
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testPointerClickCancels() {
        var s = Script()
        s.hold(.rightControl)
        s.hold([.rightControl, .rightShift])
        s.click()  // Ctrl+Shift+click
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testResetCancelsAndClearsState() {
        var s = Script()
        s.hold(.rightControl)
        s.hold([.rightControl, .rightShift])
        s.reset()  // app lost focus with keys down
        XCTAssertEqual(s.detector.state, .idle)
        XCTAssertEqual(s.detector.held, [])
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testHoldingTooLongCancels() {
        var s = Script()
        s.hold(.leftControl)
        s.hold([.leftControl, .leftShift])
        s.hold(.leftControl, after: 2.0)
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testHoldJustUnderLimitFires() {
        var s = Script()
        s.hold(.leftControl)
        s.hold([.leftControl, .leftShift])
        s.hold(.leftControl, after: 1.4)
        XCTAssertEqual(s.fired, [.leftToRight])
    }

    func testTimeGoingBackwardsDoesNotFire() {
        var detector = DirectionChordDetector()
        _ = detector.handle(.modifiersChanged([.leftControl, .leftShift], at: 10))
        XCTAssertNil(detector.handle(.modifiersChanged([.leftControl], at: 9)))
    }

    // MARK: Repetition and debounce

    func testRepeatedTapsFireEachTime() {
        var s = Script()
        for _ in 0..<3 { s.tap(.rightControl, .rightShift, gap: 0.08) }
        XCTAssertEqual(s.fired, [.rightToLeft, .rightToLeft, .rightToLeft])
    }

    func testRepressingShiftWhileControlHeldRearms() {
        var s = Script()
        s.hold(.leftControl)
        s.hold([.leftControl, .rightShift])
        s.hold(.leftControl)  // fire RTL
        s.hold([.leftControl, .leftShift], after: 0.2)
        s.hold(.leftControl)  // fire LTR
        s.hold([])
        XCTAssertEqual(s.fired, [.rightToLeft, .leftToRight])
    }

    func testDebounceSuppressesBounce() {
        var s = Script()
        s.hold(.leftControl, after: 0.01)
        s.hold([.leftControl, .leftShift], after: 0.01)
        s.hold(.leftControl, after: 0.01)  // fires
        s.hold([.leftControl, .leftShift], after: 0.01)  // bounce
        s.hold(.leftControl, after: 0.01)  // within debounce
        XCTAssertEqual(s.fired, [.leftToRight])
    }

    func testCancelledChordNeedsFullReleaseOrRepress() {
        var s = Script()
        s.hold(.leftControl)
        s.hold([.leftControl, .leftShift])
        s.key()
        XCTAssertEqual(s.detector.state, .spent)
        s.hold(.leftControl)  // release shift: no fire
        XCTAssertEqual(s.fired, [])
        s.hold([.leftControl, .leftShift], after: 0.2)  // deliberate re-press
        s.hold(.leftControl)
        XCTAssertEqual(s.fired, [.leftToRight])
    }

    // MARK: Interleaving with normal typing

    func testShiftForCapitalsDoesNotArm() {
        var s = Script()
        s.hold(.leftShift)
        s.key()
        s.hold([])
        s.key()
        s.hold(.rightShift)
        s.key()
        s.hold([])
        XCTAssertEqual(s.fired, [])
        XCTAssertEqual(s.detector.state, .idle)
    }

    func testControlShortcutThenChord() {
        var s = Script()
        s.hold(.leftControl)
        s.key()  // Ctrl+A (beginning of line)
        s.hold([.leftControl, .leftShift])
        s.hold(.leftControl)
        s.hold([])
        XCTAssertEqual(s.fired, [.leftToRight], "a Control shortcut before the chord does not poison it")
    }

    func testTypingBetweenChords() {
        var s = Script()
        s.key()
        s.key()
        s.tap(.rightControl, .rightShift)
        s.key()
        s.hold(.leftShift)
        s.key()
        s.hold([])
        s.tap(.leftControl, .leftShift)
        s.key()
        XCTAssertEqual(s.fired, [.rightToLeft, .leftToRight])
    }

    func testOptionReleasedLeavesSpentUntilAllReleased() {
        var s = Script()
        s.hold(.leftOption)
        s.hold([.leftOption, .leftControl, .leftShift])
        s.hold([.leftControl, .leftShift])
        s.hold([])
        XCTAssertEqual(s.fired, [])
        XCTAssertEqual(s.detector.state, .idle)
        s.hold(.leftOption)
        s.hold([])
        XCTAssertEqual(s.detector.state, .idle)
    }

    func testSpentWithOnlyOthersHeldWaits() {
        var s = Script()
        s.hold([.leftCommand, .leftControl])
        XCTAssertEqual(s.detector.state, .spent)
        s.hold(.leftCommand)
        XCTAssertEqual(s.detector.state, .spent)
        s.hold([])
        XCTAssertEqual(s.detector.state, .idle)
    }

    func testTwoControlsAloneSpend() {
        var s = Script()
        s.hold([.leftControl, .rightControl])
        XCTAssertEqual(s.detector.state, .spent)
    }

    // MARK: Right Option as Right Control

    func testRightOptionRightShiftSetsRTL() {
        // A MacBook has Right Option where a PC keyboard has Right Control.
        var s = Script()
        s.tap(.rightOption, .rightShift)
        XCTAssertEqual(s.fired, [.rightToLeft])
        var same = Script(.sameSideOnly)
        same.tap(.rightOption, .rightShift)
        XCTAssertEqual(same.fired, [.rightToLeft])
        XCTAssertEqual(s.detector.chordDirection(for: [.rightOption, .leftShift]), .leftToRight)
    }

    func testRightOptionChordCanBeTurnedOff() {
        var s = Script()
        s.detector.configuration.rightOptionIsControl = false
        s.tap(.rightOption, .rightShift)
        XCTAssertEqual(s.fired, [])
    }

    func testTypingWithRightOptionAndShiftDoesNotFire() {
        // ⌥⇧K and the like still type their characters.
        var s = Script()
        s.hold(.rightOption)
        s.hold([.rightOption, .rightShift])
        s.key()
        s.hold(.rightOption)
        s.hold([])
        XCTAssertEqual(s.fired, [])
    }

    func testRightOptionWithRightControlStaysAnExtraKey() {
        var s = Script()
        s.tap([.rightControl, .rightOption], .rightShift)
        XCTAssertEqual(s.fired, [])
        XCTAssertNil(s.detector.chordDirection(for: [.leftControl, .rightOption, .rightShift]))
    }

    func testConfigurationCanChangeAtRuntime() {
        var s = Script(.windowsCompatible)
        s.detector.configuration.matching = .sameSideOnly
        s.tap(.leftControl, .rightShift)
        XCTAssertEqual(s.fired, [])
    }
}
