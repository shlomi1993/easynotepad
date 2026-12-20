import AppKit
import IOKit.hidsystem
import NotepadCore
import XCTest

@testable import Notepad

/// The AppKit side of the chord: decoding real `NSEvent` flags.
///
/// These events are built with `NSEvent.keyEvent(with: .flagsChanged…)`, the
/// same type AppKit delivers, but they do not come from a keyboard. The UI
/// tests and `docs/parity.md` cover what is and isn't verified with hardware.
final class ChordMonitorTests: XCTestCase {
    private var time: TimeInterval = 1000

    private func flags(_ keys: ModifierKeys) -> NSEvent.ModifierFlags {
        var raw: UInt = 0
        if keys.contains(.leftControl) { raw |= UInt(NX_DEVICELCTLKEYMASK) | NSEvent.ModifierFlags.control.rawValue }
        if keys.contains(.rightControl) { raw |= UInt(NX_DEVICERCTLKEYMASK) | NSEvent.ModifierFlags.control.rawValue }
        if keys.contains(.leftShift) { raw |= UInt(NX_DEVICELSHIFTKEYMASK) | NSEvent.ModifierFlags.shift.rawValue }
        if keys.contains(.rightShift) { raw |= UInt(NX_DEVICERSHIFTKEYMASK) | NSEvent.ModifierFlags.shift.rawValue }
        if keys.contains(.leftOption) { raw |= UInt(NX_DEVICELALTKEYMASK) | NSEvent.ModifierFlags.option.rawValue }
        if keys.contains(.rightOption) { raw |= UInt(NX_DEVICERALTKEYMASK) | NSEvent.ModifierFlags.option.rawValue }
        if keys.contains(.leftCommand) { raw |= UInt(NX_DEVICELCMDKEYMASK) | NSEvent.ModifierFlags.command.rawValue }
        return NSEvent.ModifierFlags(rawValue: raw)
    }

    private func flagsEvent(_ keys: ModifierKeys, keyCode: UInt16, deviceBits: Bool = true) -> NSEvent {
        time += 0.05
        var modifierFlags = flags(keys)
        if !deviceBits {
            modifierFlags = modifierFlags.intersection(.deviceIndependentFlagsMask)
        }
        return NSEvent.keyEvent(
            with: .flagsChanged, location: .zero, modifierFlags: modifierFlags, timestamp: time, windowNumber: 0, context: nil,
            characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: keyCode)!
    }

    private func keyEvent() -> NSEvent {
        time += 0.05
        return NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: time, windowNumber: 0, context: nil, characters: "a",
            charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0)!
    }

    private func run(_ monitor: ChordMonitor, _ events: [NSEvent]) -> [WritingDirection] {
        var fired: [WritingDirection] = []
        monitor.onChord = { direction, _ in fired.append(direction) }
        events.forEach(monitor.handle)
        return fired
    }

    func testDeviceMaskConstantsMatchSDK() {
        XCTAssertEqual(DeviceModifierMask.leftControl, UInt64(NX_DEVICELCTLKEYMASK))
        XCTAssertEqual(DeviceModifierMask.rightControl, UInt64(NX_DEVICERCTLKEYMASK))
        XCTAssertEqual(DeviceModifierMask.leftShift, UInt64(NX_DEVICELSHIFTKEYMASK))
        XCTAssertEqual(DeviceModifierMask.rightShift, UInt64(NX_DEVICERSHIFTKEYMASK))
        XCTAssertEqual(DeviceModifierMask.leftOption, UInt64(NX_DEVICELALTKEYMASK))
        XCTAssertEqual(DeviceModifierMask.rightOption, UInt64(NX_DEVICERALTKEYMASK))
        XCTAssertEqual(DeviceModifierMask.leftCommand, UInt64(NX_DEVICELCMDKEYMASK))
        XCTAssertEqual(DeviceModifierMask.rightCommand, UInt64(NX_DEVICERCMDKEYMASK))
        XCTAssertEqual(DeviceModifierMask.anyShift, UInt64(NSEvent.ModifierFlags.shift.rawValue))
        XCTAssertEqual(DeviceModifierMask.anyControl, UInt64(NSEvent.ModifierFlags.control.rawValue))
        XCTAssertEqual(DeviceModifierMask.anyOption, UInt64(NSEvent.ModifierFlags.option.rawValue))
        XCTAssertEqual(DeviceModifierMask.anyCommand, UInt64(NSEvent.ModifierFlags.command.rawValue))
        XCTAssertEqual(DeviceModifierMask.function, UInt64(NSEvent.ModifierFlags.function.rawValue))
    }

    func testRightControlRightShiftFromNSEvents() {
        let monitor = ChordMonitor()
        let fired = run(
            monitor,
            [
                flagsEvent(.rightControl, keyCode: ModifierKeyCode.rightControl),
                flagsEvent([.rightControl, .rightShift], keyCode: ModifierKeyCode.rightShift),
                flagsEvent(.rightControl, keyCode: ModifierKeyCode.rightShift),
                flagsEvent([], keyCode: ModifierKeyCode.rightControl),
            ])
        XCTAssertEqual(fired, [.rightToLeft])
    }

    func testMacBookLeftControlRightShiftFromNSEvents() {
        let monitor = ChordMonitor(matching: .windowsCompatible)
        let fired = run(
            monitor,
            [
                flagsEvent(.leftControl, keyCode: ModifierKeyCode.leftControl),
                flagsEvent([.leftControl, .rightShift], keyCode: ModifierKeyCode.rightShift),
                flagsEvent([], keyCode: ModifierKeyCode.rightShift),
            ])
        XCTAssertEqual(fired, [.rightToLeft])
        monitor.matching = .sameSideOnly
        let strict = run(
            monitor,
            [
                flagsEvent(.leftControl, keyCode: ModifierKeyCode.leftControl),
                flagsEvent([.leftControl, .rightShift], keyCode: ModifierKeyCode.rightShift),
                flagsEvent([], keyCode: ModifierKeyCode.rightShift),
            ])
        XCTAssertEqual(strict, [])
    }

    func testMacBookRightOptionRightShiftFromNSEvents() {
        // The key in the Right Control position on a Mac keyboard is Right
        // Option: this is what a MacBook sends for the Windows hand position.
        let monitor = ChordMonitor()
        let events = {
            [
                self.flagsEvent(.rightOption, keyCode: ModifierKeyCode.rightOption),
                self.flagsEvent([.rightOption, .rightShift], keyCode: ModifierKeyCode.rightShift),
                self.flagsEvent(.rightOption, keyCode: ModifierKeyCode.rightShift),
                self.flagsEvent([], keyCode: ModifierKeyCode.rightOption),
            ]
        }
        XCTAssertEqual(run(monitor, events()), [.rightToLeft])
        monitor.rightOptionIsControl = false
        XCTAssertEqual(run(monitor, events()), [])
    }

    func testTypingDuringChordCancelsFromNSEvents() {
        let monitor = ChordMonitor()
        let fired = run(
            monitor,
            [
                flagsEvent(.leftControl, keyCode: ModifierKeyCode.leftControl),
                flagsEvent([.leftControl, .leftShift], keyCode: ModifierKeyCode.leftShift),
                keyEvent(),
                flagsEvent([], keyCode: ModifierKeyCode.leftShift),
            ])
        XCTAssertEqual(fired, [])
    }

    func testKeyboardWithoutDeviceBitsUsesKeyCodes() {
        let monitor = ChordMonitor()
        let fired = run(
            monitor,
            [
                flagsEvent(.leftControl, keyCode: ModifierKeyCode.leftControl, deviceBits: false),
                flagsEvent([.leftControl, .rightShift], keyCode: ModifierKeyCode.rightShift, deviceBits: false),
                flagsEvent(.leftControl, keyCode: ModifierKeyCode.rightShift, deviceBits: false),
                flagsEvent([], keyCode: ModifierKeyCode.leftControl, deviceBits: false),
            ])
        XCTAssertEqual(fired, [.rightToLeft])
    }

    func testDisabledMonitorIgnoresChords() {
        let monitor = ChordMonitor()
        monitor.isEnabled = false
        let fired = run(
            monitor,
            [
                flagsEvent(.leftControl, keyCode: ModifierKeyCode.leftControl),
                flagsEvent([.leftControl, .leftShift], keyCode: ModifierKeyCode.leftShift),
                flagsEvent([], keyCode: ModifierKeyCode.leftShift),
            ])
        XCTAssertEqual(fired, [])
    }

    func testMouseDownCancels() {
        let monitor = ChordMonitor()
        let click = NSEvent.mouseEvent(
            with: .leftMouseDown, location: .zero, modifierFlags: [], timestamp: time, windowNumber: 0, context: nil, eventNumber: 0,
            clickCount: 1, pressure: 1)!
        let fired = run(
            monitor,
            [
                flagsEvent(.leftControl, keyCode: ModifierKeyCode.leftControl),
                flagsEvent([.leftControl, .leftShift], keyCode: ModifierKeyCode.leftShift),
                click,
                flagsEvent([], keyCode: ModifierKeyCode.leftShift),
            ])
        XCTAssertEqual(fired, [])
    }

    /// End to end inside the app: events posted to the app's event queue pass
    /// through the real local monitor and change the tab's direction.
    func testPostedEventsSwitchTheActiveTab() throws {
        let app = AppModel.shared
        app.launch()
        let controller = app.newWindow()
        defer { controller.window?.close() }
        let window = try XCTUnwrap(controller.window)
        let tab = try XCTUnwrap(controller.model.selectedTab)
        tab.setDirection(.leftToRight, announce: false)
        app.chordMonitor.reset()
        func post(_ keys: ModifierKeys, _ keyCode: UInt16) {
            time += 0.05
            let event = NSEvent.keyEvent(
                with: .flagsChanged, location: .zero, modifierFlags: flags(keys), timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false,
                keyCode: keyCode)!
            NSApp.postEvent(event, atStart: false)
            // Pull the event through NSApplication, which runs local monitors.
            while let next = NSApp.nextEvent(matching: .any, until: Date().addingTimeInterval(0.02), inMode: .default, dequeue: true) {
                NSApp.sendEvent(next)
            }
        }
        post(.leftControl, ModifierKeyCode.leftControl)
        post([.leftControl, .rightShift], ModifierKeyCode.rightShift)
        post(.leftControl, ModifierKeyCode.rightShift)
        post([], ModifierKeyCode.leftControl)
        XCTAssertEqual(tab.direction, .rightToLeft)
        Thread.sleep(forTimeInterval: 0.2)  // beyond the debounce interval
        post(.leftControl, ModifierKeyCode.leftControl)
        post([.leftControl, .leftShift], ModifierKeyCode.leftShift)
        post([], ModifierKeyCode.leftShift)
        XCTAssertEqual(tab.direction, .leftToRight)
    }
}
