import AppKit
import NotepadCore

/// Watches the app's own key and mouse events for the Windows-style
/// Control+Shift direction chords.
///
/// Uses a *local* event monitor only: it sees events sent to this app and needs
/// no Accessibility or Input Monitoring permission. It never consumes events.
final class ChordMonitor {
    private(set) var detector: DirectionChordDetector
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []

    /// Called with the direction and the window the chord was typed in.
    var onChord: ((WritingDirection, NSWindow?) -> Void)?

    var isEnabled = true {
        didSet { if !isEnabled { _ = detector.handle(.reset) } }
    }

    var matching: ChordMatching {
        get { detector.configuration.matching }
        set { detector.configuration.matching = newValue }
    }

    var rightOptionIsControl: Bool {
        get { detector.configuration.rightOptionIsControl }
        set { detector.configuration.rightOptionIsControl = newValue }
    }

    init(matching: ChordMatching = .windowsCompatible) {
        detector = DirectionChordDetector(configuration: .init(matching: matching))
    }

    deinit { stop() }

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]) {
            [weak self] event in
            self?.handle(event)
            return event
        }
        let center = NotificationCenter.default
        for name in [NSApplication.didResignActiveNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.reset() })
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
    }

    func reset() {
        _ = detector.handle(.reset)
    }

    /// Feeds one event. Internal so tests can drive it with synthetic events.
    func handle(_ event: NSEvent) {
        guard isEnabled else { return }
        switch event.type {
        case .flagsChanged:
            let keys = ModifierKeys.decode(
                rawFlags: UInt64(event.modifierFlags.rawValue), keyCode: event.keyCode, previous: detector.held)
            let before = detector.state
            if let direction = detector.handle(.modifiersChanged(keys, at: event.timestamp)) {
                Log.chord.info("chord fired: \(direction.shortLabel, privacy: .public) keys=\(keys.description, privacy: .public)")
                onChord?(direction, event.window)
            } else if before != detector.state {
                Log.chord.debug(
                    "chord state \(String(describing: self.detector.state), privacy: .public) keys=\(keys.description, privacy: .public)")
            }
        case .keyDown:
            _ = detector.handle(.keyDown(at: event.timestamp))
        default:
            _ = detector.handle(.pointerDown)
        }
    }
}
