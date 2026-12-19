import AppKit
import Carbon
import NotepadCore

/// Switches the keyboard input source to match the writing direction, and
/// reports input source changes. Uses only the public Text Input Sources API;
/// both behaviours are opt-in.
final class InputSourceSwitcher {
    static let rightToLeftLanguages: [String] = ["he", "iw", "yi", "ar", "fa", "ur", "ps", "sd", "ug", "ckb", "dv", "syr"]

    /// Called when the user changes the input source (not when this class does).
    var onUserChangedSource: ((WritingDirection) -> Void)?

    private var observer: NSObjectProtocol?
    private var isSwitching = false

    init() {}

    deinit { stopObserving() }

    // MARK: Switching

    /// Selects an input source for `direction`. Returns true if a change was made.
    @discardableResult
    func select(for direction: WritingDirection) -> Bool {
        guard Self.currentDirection() != direction else { return false }
        let source: TISInputSource?
        switch direction {
        case .rightToLeft:
            source = Self.preferredRightToLeftSource()
        case .leftToRight:
            source = TISCopyCurrentASCIICapableKeyboardInputSource()?.takeRetainedValue()
        }
        guard let source else {
            Log.input.info("no input source for \(direction.shortLabel, privacy: .public)")
            return false
        }
        isSwitching = true
        let status = TISSelectInputSource(source)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.isSwitching = false }
        return status == noErr
    }

    /// The direction of the current keyboard input source's primary language.
    static func currentDirection() -> WritingDirection? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return nil }
        return direction(of: source)
    }

    static func direction(of source: TISInputSource) -> WritingDirection? {
        guard let primary = languages(of: source).first else { return nil }
        return direction(forLanguage: primary)
    }

    static func direction(forLanguage language: String) -> WritingDirection {
        let code = language.split(separator: "-").first.map(String.init) ?? language
        return rightToLeftLanguages.contains(code) ? .rightToLeft : .leftToRight
    }

    static func languages(of source: TISInputSource) -> [String] {
        guard let pointer = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) else { return [] }
        let array = Unmanaged<CFArray>.fromOpaque(pointer).takeUnretainedValue()
        return (array as? [String]) ?? []
    }

    /// The enabled keyboard sources, Hebrew first, then other RTL languages.
    static func preferredRightToLeftSource() -> TISInputSource? {
        let filter: [CFString: Any] = [
            kTISPropertyInputSourceCategory: kTISCategoryKeyboardInputSource as Any,
            kTISPropertyInputSourceIsSelectCapable: true,
        ]
        guard let list = TISCreateInputSourceList(filter as CFDictionary, false)?.takeRetainedValue() as? [TISInputSource] else {
            return nil
        }
        let rtl = list.filter { direction(of: $0) == .rightToLeft }
        return rtl.first { languages(of: $0).first == "he" } ?? rtl.first
    }

    // MARK: Observing

    func startObserving() {
        guard observer == nil else { return }
        let name = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
        observer = DistributedNotificationCenter.default().addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            guard let self, !self.isSwitching, let direction = Self.currentDirection() else { return }
            self.onUserChangedSource?(direction)
        }
    }

    func stopObserving() {
        if let observer { DistributedNotificationCenter.default().removeObserver(observer) }
        observer = nil
    }
}
