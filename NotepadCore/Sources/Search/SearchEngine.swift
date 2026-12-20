import Foundation

/// Find and replace options. Notepad has Match case and Wrap around; this app
/// adds Whole word and Regular expression.
public struct SearchOptions: Codable, Equatable, Sendable {
    public var matchCase: Bool
    public var wholeWord: Bool
    public var useRegex: Bool
    public var wrapAround: Bool

    public init(matchCase: Bool = false, wholeWord: Bool = false, useRegex: Bool = false, wrapAround: Bool = true) {
        self.matchCase = matchCase
        self.wholeWord = wholeWord
        self.useRegex = useRegex
        self.wrapAround = wrapAround
    }
}

public enum SearchDirection: Sendable {
    case forward
    case backward
}

/// One match found by a search.
public struct SearchMatch: Equatable, Sendable {
    public var range: NSRange
    /// True if the search passed the end (or start) of the document and
    /// continued from the other end.
    public var wrapped: Bool
}

public enum SearchError: Error, Equatable, LocalizedError {
    case emptyPattern
    case invalidRegex(String)

    public var errorDescription: String? {
        switch self {
        case .emptyPattern: return "Enter text to find."
        case .invalidRegex(let message): return "Invalid regular expression: \(message)"
        }
    }
}

/// A compiled search. All ranges are UTF-16 `NSRange`s, which is what
/// `NSTextView` uses.
public struct SearchEngine {
    public let pattern: String
    public let options: SearchOptions
    private let regex: NSRegularExpression?

    public init(pattern: String, options: SearchOptions) throws {
        guard !pattern.isEmpty else { throw SearchError.emptyPattern }
        self.pattern = pattern
        self.options = options
        // Case-insensitive NSString search is about 5x slower than ICU regex
        // on large documents, so only exact-case literal searches use it.
        if options.useRegex || options.wholeWord || !options.matchCase {
            var source = options.useRegex ? pattern : NSRegularExpression.escapedPattern(for: pattern)
            if options.wholeWord {
                // Word characters are letters, marks, digits, and underscore in
                // any script, so this works for Hebrew as well as for patterns
                // that start or end with punctuation ("c++").
                source = "(?<![\\p{L}\\p{M}\\p{N}_])(?:" + source + ")(?![\\p{L}\\p{M}\\p{N}_])"
            }
            var regexOptions: NSRegularExpression.Options = [.anchorsMatchLines]
            if !options.matchCase { regexOptions.insert(.caseInsensitive) }
            do {
                regex = try NSRegularExpression(pattern: source, options: regexOptions)
            } catch {
                throw SearchError.invalidRegex((error as NSError).localizedFailureReason ?? error.localizedDescription)
            }
        } else {
            regex = nil
        }
    }

    // MARK: Finding

    /// Finds the next match from the current selection, like Find Next and
    /// Find Previous. Forward searches start at the end of the selection,
    /// backward searches end at its start.
    public func find(in text: NSString, from selection: NSRange, direction: SearchDirection) -> SearchMatch? {
        let length = text.length
        let selection = NSRange(
            location: min(selection.location, length), length: min(selection.length, max(0, length - selection.location)))
        switch direction {
        case .forward:
            var start = selection.location + selection.length
            if selection.length == 0, let first = firstMatch(in: text, range: NSRange(location: start, length: length - start)),
                first.location == start, first.length == 0
            {
                // An empty match at the caret: move past it.
                start += 1
            }
            if start <= length, let range = firstMatch(in: text, range: NSRange(location: start, length: length - start)) {
                return SearchMatch(range: range, wrapped: false)
            }
            guard options.wrapAround else { return nil }
            let end = min(length, selection.location + selection.length)
            if let range = firstMatch(in: text, range: NSRange(location: 0, length: end)) {
                return SearchMatch(range: range, wrapped: true)
            }
            return nil
        case .backward:
            if let range = lastMatch(in: text, range: NSRange(location: 0, length: selection.location)) {
                return SearchMatch(range: range, wrapped: false)
            }
            guard options.wrapAround else { return nil }
            let start = selection.location
            if let range = lastMatch(in: text, range: NSRange(location: start, length: length - start)) {
                return SearchMatch(range: range, wrapped: true)
            }
            return nil
        }
    }

    /// All matches in the text, in order.
    public func allMatches(in text: NSString, limit: Int = .max) -> [NSRange] {
        var result: [NSRange] = []
        let whole = NSRange(location: 0, length: text.length)
        if let regex {
            regex.enumerateMatches(in: text as String, options: [], range: whole) { match, _, stop in
                if let match {
                    result.append(match.range)
                    if result.count >= limit { stop.pointee = true }
                }
            }
        } else {
            var searchRange = whole
            while searchRange.length > 0, result.count < limit {
                let found = text.range(of: pattern, options: literalOptions, range: searchRange)
                guard found.location != NSNotFound else { break }
                result.append(found)
                let next = found.location + max(found.length, 1)
                searchRange = NSRange(location: next, length: whole.length - next)
            }
        }
        return result
    }

    /// The number of matches, as shown by the find bar.
    public func countMatches(in text: NSString) -> Int {
        if let regex {
            return regex.numberOfMatches(in: text as String, options: [], range: NSRange(location: 0, length: text.length))
        }
        return allMatches(in: text).count
    }

    // MARK: Replacing

    /// If the selected text is exactly one match, returns its replacement.
    /// Notepad's Replace replaces the current match, then finds the next one.
    public func replacement(forSelection selection: NSRange, in text: NSString, template: String) -> String? {
        guard selection.location != NSNotFound, NSMaxRange(selection) <= text.length else { return nil }
        if let regex {
            guard
                let match = regex.firstMatch(
                    in: text as String, options: [.anchored, .withoutAnchoringBounds, .withTransparentBounds], range: selection),
                match.range == selection
            else { return nil }
            return regex.replacementString(for: match, in: text as String, offset: 0, template: expandedTemplate(template))
        }
        let found = text.range(of: pattern, options: literalOptions.union(.anchored), range: selection)
        return found == selection ? template : nil
    }

    /// Replaces every match. Returns the new text and the number of
    /// replacements.
    public func replaceAll(in text: NSString, template: String) -> (text: String, count: Int) {
        let whole = NSRange(location: 0, length: text.length)
        if let regex {
            let mutable = NSMutableString(string: text)
            let count = regex.replaceMatches(in: mutable, options: [], range: whole, withTemplate: expandedTemplate(template))
            return (mutable as String, count)
        }
        let ranges = allMatches(in: text)
        guard !ranges.isEmpty else { return (text as String, 0) }
        var output = ""
        output.reserveCapacity(text.length)
        var cursor = 0
        for range in ranges {
            output += text.substring(with: NSRange(location: cursor, length: range.location - cursor))
            output += template
            cursor = NSMaxRange(range)
        }
        output += text.substring(from: cursor)
        return (output, ranges.count)
    }

    // MARK: Internals

    /// Searching part of the text: `^` and `$` still mean line starts and
    /// ends, and lookarounds and `\b` see the characters just outside the
    /// range, so a word cut by the caret is not taken for a whole word.
    private static let subrangeOptions: NSRegularExpression.MatchingOptions = [.withoutAnchoringBounds, .withTransparentBounds]

    private var literalOptions: NSString.CompareOptions {
        options.matchCase ? [.literal] : [.caseInsensitive]
    }

    private func firstMatch(in text: NSString, range: NSRange) -> NSRange? {
        guard range.location <= text.length, range.length >= 0 else { return nil }
        if let regex {
            return regex.firstMatch(in: text as String, options: Self.subrangeOptions, range: range)?.range
        }
        guard range.length > 0 else { return nil }
        let found = text.range(of: pattern, options: literalOptions, range: range)
        return found.location == NSNotFound ? nil : found
    }

    private func lastMatch(in text: NSString, range: NSRange) -> NSRange? {
        guard range.length > 0 else {
            return nil
        }
        if let regex {
            var last: NSRange?
            regex.enumerateMatches(in: text as String, options: Self.subrangeOptions, range: range) { match, _, _ in
                if let match { last = match.range }
            }
            return last
        }
        let found = text.range(of: pattern, options: literalOptions.union(.backwards), range: range)
        return found.location == NSNotFound ? nil : found
    }

    /// The replacement template. Literal searches insert the text as typed;
    /// regex searches support `$1`…`$9`, `\n`, `\t`, `\r`, and `\\`.
    private func expandedTemplate(_ template: String) -> String {
        guard options.useRegex else { return NSRegularExpression.escapedTemplate(for: template) }
        var result = ""
        var iterator = template.makeIterator()
        while let character = iterator.next() {
            guard character == "\\" else {
                result.append(character)
                continue
            }
            guard let next = iterator.next() else {
                result += "\\\\"
                break
            }
            switch next {
            case "n": result += "\n"
            case "t": result += "\t"
            case "r": result += "\r"
            default: result += "\\" + String(next)
            }
        }
        return result
    }
}
