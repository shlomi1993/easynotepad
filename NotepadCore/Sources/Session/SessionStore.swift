import Foundation

/// Reads and writes the session to disk.
///
/// Layout, mirroring Windows Notepad's WindowState and TabState folders:
///
///     <directory>/session.json      windows, tab order, and tab metadata
///     <directory>/tabs/<uuid>.txt   unsaved text of dirty or untitled tabs (UTF-8)
///
/// Every write is atomic, so a crash mid-write leaves the previous session.
public final class SessionStore: @unchecked Sendable {
    public let directory: URL
    private let fileManager: FileManager
    private let lock = NSLock()

    public init(directory: URL, fileManager: FileManager = .default) {
        self.directory = directory
        self.fileManager = fileManager
    }

    /// The default location inside Application Support (inside the sandbox
    /// container when sandboxed).
    public static func defaultDirectory(fileManager: FileManager = .default) -> URL {
        let base =
            (try? fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? fileManager.temporaryDirectory
        return base.appendingPathComponent("Notepad", isDirectory: true).appendingPathComponent("Session", isDirectory: true)
    }

    var sessionURL: URL { directory.appendingPathComponent("session.json") }
    var tabsDirectory: URL { directory.appendingPathComponent("tabs", isDirectory: true) }

    func textURL(for id: UUID) -> URL {
        tabsDirectory.appendingPathComponent(id.uuidString).appendingPathExtension("txt")
    }

    /// Writes the session.
    ///
    /// - Parameters:
    ///   - snapshot: The full session.
    ///   - texts: Text of tabs that changed since the last write. Tabs that need
    ///     stored text but are absent here keep their previously stored file.
    public func write(_ snapshot: SessionSnapshot, texts: [UUID: String]) throws {
        lock.lock()
        defer { lock.unlock() }
        try fileManager.createDirectory(at: tabsDirectory, withIntermediateDirectories: true)
        for (id, text) in texts {
            guard let tab = snapshot.tab(withID: id), tab.needsStoredText else { continue }
            try Data(text.utf8).write(to: textURL(for: id), options: .atomic)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        try encoder.encode(snapshot).write(to: sessionURL, options: .atomic)
        removeStaleTexts(keeping: Set(snapshot.tabs.filter(\.needsStoredText).map(\.id)))
    }

    /// Loads the session, or nil if there is none or it cannot be read.
    public func load() -> (snapshot: SessionSnapshot, texts: [UUID: String])? {
        lock.lock()
        defer { lock.unlock() }
        guard let data = try? Data(contentsOf: sessionURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let snapshot = try? decoder.decode(SessionSnapshot.self, from: data),
            snapshot.version <= SessionSnapshot.currentVersion
        else { return nil }
        var texts: [UUID: String] = [:]
        for tab in snapshot.tabs where tab.needsStoredText {
            if let data = try? Data(contentsOf: textURL(for: tab.id)) {
                texts[tab.id] = String(decoding: data, as: UTF8.self)
            }
        }
        return (snapshot, texts)
    }

    /// Deletes the stored session.
    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        try? fileManager.removeItem(at: directory)
    }

    private func removeStaleTexts(keeping ids: Set<UUID>) {
        guard let files = try? fileManager.contentsOfDirectory(at: tabsDirectory, includingPropertiesForKeys: nil) else { return }
        for file in files {
            let name = file.deletingPathExtension().lastPathComponent
            if let id = UUID(uuidString: name), ids.contains(id) { continue }
            try? fileManager.removeItem(at: file)
        }
    }
}
