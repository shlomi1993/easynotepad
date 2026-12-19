import AppKit
import os

enum Log {
    static let chord = Logger(subsystem: "io.github.shlomi1993.Notepad", category: "chord")
    static let session = Logger(subsystem: "io.github.shlomi1993.Notepad", category: "session")
    static let file = Logger(subsystem: "io.github.shlomi1993.Notepad", category: "file")
    static let input = Logger(subsystem: "io.github.shlomi1993.Notepad", category: "input")
}

enum Accessibility {
    /// Asks VoiceOver to speak a message, such as a direction change.
    static func announce(_ message: String) {
        let element: Any = NSApp.keyWindow ?? NSApp.mainWindow ?? NSApp as Any
        NSAccessibility.post(
            element: element,
            notification: .announcementRequested,
            userInfo: [
                .announcement: message,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ])
    }
}
