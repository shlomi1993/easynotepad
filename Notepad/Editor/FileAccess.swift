import Foundation
import NotepadCore

/// File reading and writing in the sandbox, with security-scoped bookmarks.
enum FileAccess {
    /// Notepad on Windows 11 refuses files over about 1 GB.
    static let maximumFileSize: Int64 = 1_024 * 1_024 * 1_024
    /// Above this, spell checking is paused for responsiveness.
    static let largeFileThreshold = 20 * 1_024 * 1_024

    enum Failure: LocalizedError {
        case tooLarge(Int64)
        case unreadable(URL, Error)
        case unwritable(URL, Error)

        var errorDescription: String? {
            switch self {
            case .tooLarge(let size):
                let formatted = ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
                return "This file is too large to open (\(formatted)). EasyNotepad opens files up to 1 GB."
            case let .unreadable(url, error):
                return "“\(url.lastPathComponent)” couldn’t be opened. \(error.localizedDescription)"
            case let .unwritable(url, error):
                return "“\(url.lastPathComponent)” couldn’t be saved. \(error.localizedDescription)"
            }
        }
    }

    /// Reads and decodes a file. Safe to call off the main thread.
    static func read(_ url: URL, encoding: TextEncoding? = nil, defaultLineEnding: LineEnding) throws -> (DecodedText, Date?) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let values = try url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            if let size = values.fileSize, Int64(size) > maximumFileSize { throw Failure.tooLarge(Int64(size)) }
            let data = try Data(contentsOf: url, options: .mappedIfSafe)
            return (TextCodec.decode(data, encoding: encoding, defaultLineEnding: defaultLineEnding), values.contentModificationDate)
        } catch let failure as Failure {
            throw failure
        } catch {
            throw Failure.unreadable(url, error)
        }
    }

    /// Writes bytes in place. Sandboxed apps may not create the temporary
    /// sibling file an atomic write needs, so this writes directly, as Notepad
    /// does.
    static func write(_ data: Data, to url: URL) throws -> Date? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            try data.write(to: url, options: [])
            return try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        } catch {
            throw Failure.unwritable(url, error)
        }
    }

    static func modificationDate(of url: URL) -> Date? {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        return try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    static func bookmark(for url: URL) -> Data? {
        try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    /// Resolves a bookmark without starting access (tabs start and hold their
    /// own access in `TabModel.attach`). A stale bookmark, left by a moved or
    /// renamed file, is replaced by a fresh one in `bookmark`.
    static func resolve(bookmark: Data) -> (url: URL, bookmark: Data)? {
        var stale = false
        guard
            let url = try? URL(resolvingBookmarkData: bookmark, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale)
        else { return nil }
        guard stale else { return (url, bookmark) }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        return (url, Self.bookmark(for: url) ?? bookmark)
    }

    /// True if the file exists. In the sandbox this needs the file's access.
    static func exists(_ url: URL) -> Bool {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        return FileManager.default.fileExists(atPath: url.path)
    }
}
