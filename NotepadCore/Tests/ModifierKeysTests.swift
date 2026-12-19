import XCTest

@testable import NotepadCore

final class ModifierKeysTests: XCTestCase {
    typealias M = DeviceModifierMask

    func testDecodesDeviceBits() {
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyControl | M.leftControl), [.leftControl])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyControl | M.rightControl), [.rightControl])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyShift | M.leftShift), [.leftShift])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyShift | M.rightShift), [.rightShift])
        XCTAssertEqual(
            ModifierKeys.decode(rawFlags: M.anyShift | M.anyControl | M.rightShift | M.leftControl),
            [.leftControl, .rightShift])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyOption | M.leftOption), [.leftOption])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyOption | M.rightOption), [.rightOption])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyCommand | M.leftCommand), [.leftCommand])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyCommand | M.rightCommand), [.rightCommand])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.function), [.function])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: 0), [])
    }

    func testCapsLockIsIgnored() {
        let capsLock: UInt64 = 1 << 16
        XCTAssertEqual(ModifierKeys.decode(rawFlags: capsLock), [])
    }

    func testMaskValuesMatchIOLLEventHeader() {
        // Values from IOKit/hidsystem/IOLLEvent.h (macOS 15 SDK).
        XCTAssertEqual(M.leftControl, 0x0001)
        XCTAssertEqual(M.leftShift, 0x0002)
        XCTAssertEqual(M.rightShift, 0x0004)
        XCTAssertEqual(M.leftCommand, 0x0008)
        XCTAssertEqual(M.rightCommand, 0x0010)
        XCTAssertEqual(M.leftOption, 0x0020)
        XCTAssertEqual(M.rightOption, 0x0040)
        XCTAssertEqual(M.rightControl, 0x2000)
    }

    func testFallbackWithoutDeviceBitsUsesKeyCode() {
        // A keyboard that reports only device-independent bits.
        let pressedRightShift = ModifierKeys.decode(rawFlags: M.anyShift, keyCode: ModifierKeyCode.rightShift, previous: [])
        XCTAssertEqual(pressedRightShift, [.rightShift])
        let pressedRightControl = ModifierKeys.decode(
            rawFlags: M.anyShift | M.anyControl, keyCode: ModifierKeyCode.rightControl, previous: pressedRightShift)
        XCTAssertEqual(pressedRightControl, [.rightShift, .rightControl])
        let releasedShift = ModifierKeys.decode(rawFlags: M.anyControl, keyCode: ModifierKeyCode.rightShift, previous: pressedRightControl)
        XCTAssertEqual(releasedShift, [.rightControl])
        let releasedAll = ModifierKeys.decode(rawFlags: 0, keyCode: ModifierKeyCode.rightControl, previous: releasedShift)
        XCTAssertEqual(releasedAll, [])
    }

    func testFallbackWithBothShiftsThenOneReleased() {
        let both: ModifierKeys = [.leftShift, .rightShift]
        let afterLeftUp = ModifierKeys.decode(rawFlags: M.anyShift, keyCode: ModifierKeyCode.leftShift, previous: both)
        XCTAssertEqual(afterLeftUp, [.rightShift])
    }

    func testFallbackWithoutKeyCodeKeepsPreviousSideOrGuessesLeft() {
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyControl, previous: [.rightControl]), [.rightControl])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyControl), [.leftControl])
        XCTAssertEqual(ModifierKeys.decode(rawFlags: M.anyOption | M.anyCommand), [.leftOption, .leftCommand])
    }

    func testFallbackRepeatedPressOfSameKey() {
        let state = ModifierKeys.decode(rawFlags: M.anyShift, keyCode: ModifierKeyCode.leftShift, previous: [.leftShift])
        XCTAssertEqual(state, [.leftShift])
    }

    func testKeyCodeMapping() {
        XCTAssertEqual(ModifierKeyCode.modifier(for: 56), .leftShift)
        XCTAssertEqual(ModifierKeyCode.modifier(for: 60), .rightShift)
        XCTAssertEqual(ModifierKeyCode.modifier(for: 59), .leftControl)
        XCTAssertEqual(ModifierKeyCode.modifier(for: 62), .rightControl)
        XCTAssertEqual(ModifierKeyCode.modifier(for: 58), .leftOption)
        XCTAssertEqual(ModifierKeyCode.modifier(for: 61), .rightOption)
        XCTAssertEqual(ModifierKeyCode.modifier(for: 55), .leftCommand)
        XCTAssertEqual(ModifierKeyCode.modifier(for: 54), .rightCommand)
        XCTAssertEqual(ModifierKeyCode.modifier(for: 63), .function)
        XCTAssertNil(ModifierKeyCode.modifier(for: ModifierKeyCode.capsLock))
        XCTAssertNil(ModifierKeyCode.modifier(for: 0))
    }

    func testDescription() {
        XCTAssertEqual(ModifierKeys([.leftControl, .rightShift]).description, "[LCtrl+RShift]")
        XCTAssertEqual(ModifierKeys([]).description, "[]")
        XCTAssertEqual(
            ModifierKeys([.rightControl, .leftShift, .leftOption, .rightOption, .leftCommand, .rightCommand, .function]).description,
            "[RCtrl+LShift+LOpt+ROpt+LCmd+RCmd+Fn]")
    }
}
