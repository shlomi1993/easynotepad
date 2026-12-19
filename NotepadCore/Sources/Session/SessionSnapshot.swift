import Foundation

/// The saved state of one tab.
public struct TabSnapshot: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    /// Security-scoped bookmark of the file, if the tab has one.
    public var fileBookmark: Data?
    /// Last known path of the file, for display and as a fallback.
    public var filePath: String?
    /// Title shown on the tab.
    public var displayName: String
    public var encoding: TextEncoding
    public var lineEnding: LineEnding
    public var direction: WritingDirection
    /// True if the tab had unsaved changes; its text is then stored alongside.
    public var isDirty: Bool
    public var selectionLocation: Int
    public var selectionLength: Int
    public var zoomPercent: Int
    /// Modification date of the file when it was last loaded or saved.
    public var fileModificationDate: Date?

    public init(
        id: UUID = UUID(),
        fileBookmark: Data? = nil,
        filePath: String? = nil,
        displayName: String,
        encoding: TextEncoding = .utf8,
        lineEnding: LineEnding = .lf,
        direction: WritingDirection = .leftToRight,
        isDirty: Bool = false,
        selectionLocation: Int = 0,
        selectionLength: Int = 0,
        zoomPercent: Int = 100,
        fileModificationDate: Date? = nil
    ) {
        self.id = id
        self.fileBookmark = fileBookmark
        self.filePath = filePath
        self.displayName = displayName
        self.encoding = encoding
        self.lineEnding = lineEnding
        self.direction = direction
        self.isDirty = isDirty
        self.selectionLocation = selectionLocation
        self.selectionLength = selectionLength
        self.zoomPercent = zoomPercent
        self.fileModificationDate = fileModificationDate
    }

    /// True if the tab's text must be stored in the session: unsaved edits, or
    /// an untitled tab with content.
    public var needsStoredText: Bool { isDirty || filePath == nil }

    // Tolerate snapshots written by older versions that lack newer keys.
    enum CodingKeys: String, CodingKey {
        case id, fileBookmark, filePath, displayName, encoding, lineEnding, direction, isDirty
        case selectionLocation, selectionLength, zoomPercent, fileModificationDate
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        fileBookmark = try c.decodeIfPresent(Data.self, forKey: .fileBookmark)
        filePath = try c.decodeIfPresent(String.self, forKey: .filePath)
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName) ?? "Untitled"
        encoding = (try? c.decode(TextEncoding.self, forKey: .encoding)) ?? .utf8
        lineEnding = (try? c.decode(LineEnding.self, forKey: .lineEnding)) ?? .lf
        direction = (try? c.decode(WritingDirection.self, forKey: .direction)) ?? .leftToRight
        isDirty = try c.decodeIfPresent(Bool.self, forKey: .isDirty) ?? false
        selectionLocation = try c.decodeIfPresent(Int.self, forKey: .selectionLocation) ?? 0
        selectionLength = try c.decodeIfPresent(Int.self, forKey: .selectionLength) ?? 0
        zoomPercent = try c.decodeIfPresent(Int.self, forKey: .zoomPercent) ?? 100
        fileModificationDate = try c.decodeIfPresent(Date.self, forKey: .fileModificationDate)
    }
}

/// A window frame in screen coordinates.
public struct WindowFrame: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

/// The saved state of one window: its tabs in order.
public struct WindowSnapshot: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var tabIDs: [UUID]
    public var selectedTabID: UUID?
    public var frame: WindowFrame?

    public init(id: UUID = UUID(), tabIDs: [UUID], selectedTabID: UUID? = nil, frame: WindowFrame? = nil) {
        self.id = id
        self.tabIDs = tabIDs
        self.selectedTabID = selectedTabID
        self.frame = frame
    }
}

/// Everything needed to restore the app after quitting or crashing.
public struct SessionSnapshot: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var windows: [WindowSnapshot]
    public var tabs: [TabSnapshot]

    public init(windows: [WindowSnapshot] = [], tabs: [TabSnapshot] = []) {
        self.version = Self.currentVersion
        self.windows = windows
        self.tabs = tabs
    }

    public func tab(withID id: UUID) -> TabSnapshot? {
        tabs.first { $0.id == id }
    }

    public var isEmpty: Bool { windows.allSatisfy { $0.tabIDs.isEmpty } }
}
