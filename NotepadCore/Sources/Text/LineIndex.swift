import Foundation

/// A line and column position, both 1-based, as shown in the status bar.
public struct LineColumn: Equatable, Sendable, CustomStringConvertible {
    public var line: Int
    public var column: Int
    public init(line: Int, column: Int) {
        self.line = line
        self.column = column
    }
    public var description: String { "Ln \(line), Col \(column)" }
}

/// The UTF-16 offsets where lines start in LF-normalised text, kept up to date
/// incrementally so the status bar stays cheap in very large files.
public struct LineIndex: Equatable, Sendable {
    /// Sorted start offsets; always begins with 0.
    public private(set) var lineStarts: [Int] = [0]
    /// Total UTF-16 length of the text.
    public private(set) var length: Int = 0

    public init() {}

    public init(text: NSString) {
        rebuild(text: text)
    }

    public init(_ text: String) {
        self.init(text: text as NSString)
    }

    public var lineCount: Int { lineStarts.count }

    /// Recomputes the index from scratch.
    public mutating func rebuild(text: NSString) {
        lineStarts = [0] + Self.newlineOffsets(in: text, range: NSRange(location: 0, length: text.length)).map { $0 + 1 }
        length = text.length
    }

    /// Updates the index after `editedRange` (in the new text) replaced
    /// `changeInLength` fewer or more UTF-16 units than before.
    ///
    /// This matches `NSTextStorage`'s `editedRange` and `changeInLength`.
    public mutating func applyEdit(editedRange: NSRange, changeInLength delta: Int, newText: NSString) {
        let oldEnd = editedRange.location + editedRange.length - delta
        // Remove starts inside the replaced region (strictly after its first
        // character position: a start at `location` is created by a newline
        // before the edit, which is unchanged).
        let lower = upperBound(of: editedRange.location)
        let upper = upperBound(of: oldEnd)
        var updated = Array(lineStarts[..<lower])
        let inserted = Self.newlineOffsets(in: newText, range: editedRange).map { $0 + 1 }
        updated.append(contentsOf: inserted)
        if upper < lineStarts.count {
            updated.append(contentsOf: lineStarts[upper...].lazy.map { $0 + delta })
        }
        lineStarts = updated
        length = newText.length
    }

    /// The 0-based line containing a UTF-16 offset.
    public func lineIndex(containing offset: Int) -> Int {
        max(0, upperBound(of: min(max(0, offset), length)) - 1)
    }

    /// The 1-based line and column of a UTF-16 offset.
    public func lineColumn(at offset: Int) -> LineColumn {
        let clamped = min(max(0, offset), length)
        let line = lineIndex(containing: clamped)
        return LineColumn(line: line + 1, column: clamped - lineStarts[line] + 1)
    }

    /// The UTF-16 offset where a 1-based line starts, clamped to the text.
    public func offset(ofLine line: Int) -> Int {
        let index = min(max(1, line), lineStarts.count) - 1
        return lineStarts[index]
    }

    /// Index of the first line start greater than `offset`.
    private func upperBound(of offset: Int) -> Int {
        var low = 0
        var high = lineStarts.count
        while low < high {
            let mid = (low + high) / 2
            if lineStarts[mid] <= offset { low = mid + 1 } else { high = mid }
        }
        return low
    }

    /// Offsets of LF characters within `range`.
    static func newlineOffsets(in text: NSString, range: NSRange) -> [Int] {
        guard range.length > 0 else { return [] }
        var result: [Int] = []
        let chunk = 64 * 1024
        var buffer = [unichar](repeating: 0, count: min(chunk, range.length))
        var position = range.location
        let end = range.location + range.length
        while position < end {
            let count = min(chunk, end - position)
            buffer.withUnsafeMutableBufferPointer { pointer in
                text.getCharacters(pointer.baseAddress!, range: NSRange(location: position, length: count))
                for i in 0..<count where pointer[i] == 0x0A {
                    result.append(position + i)
                }
            }
            position += count
        }
        return result
    }
}
