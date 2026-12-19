import Foundation

/// One entry of File → Open Recent.
public struct RecentFile: Codable, Equatable, Identifiable, Sendable {
    public var path: String
    public var bookmark: Data?
    public var id: String { path }

    public init(path: String, bookmark: Data? = nil) {
        self.path = path
        self.bookmark = bookmark
    }

    public var displayName: String { (path as NSString).lastPathComponent }
}

/// The most-recently-used file list.
public struct RecentFiles: Codable, Equatable, Sendable {
    public static let defaultCapacity = 10

    public private(set) var entries: [RecentFile] = []
    public var capacity: Int

    public init(capacity: Int = RecentFiles.defaultCapacity, entries: [RecentFile] = []) {
        self.capacity = capacity
        self.entries = Array(entries.prefix(capacity))
    }

    /// Moves or inserts a file at the top of the list.
    public mutating func add(_ file: RecentFile) {
        entries.removeAll { $0.path == file.path }
        entries.insert(file, at: 0)
        if entries.count > capacity { entries.removeLast(entries.count - capacity) }
    }

    public mutating func remove(path: String) {
        entries.removeAll { $0.path == path }
    }

    public mutating func clear() {
        entries.removeAll()
    }
}
