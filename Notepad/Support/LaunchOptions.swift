import Foundation

/// Process-level switches for tests.
enum LaunchOptions {
    /// Hosted unit tests run inside the app; the app then opens no windows and
    /// leaves the user's session alone.
    static var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil && !isUITesting
    }

    /// Set by the UI tests: fresh preferences, a private session folder.
    static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITesting")
    }

    /// UI tests save here instead of showing a save panel.
    static var uiTestSaveURL: URL? { url(after: "-UITestSaveURL") }

    /// UI tests open this file instead of showing an open panel.
    static var uiTestOpenURL: URL? { url(after: "-UITestOpenURL") }

    private static func url(after flag: String) -> URL? {
        let arguments = ProcessInfo.processInfo.arguments
        guard isUITesting, let index = arguments.firstIndex(of: flag), index + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[index + 1])
    }
}
