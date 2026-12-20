import AppKit
import Combine
import NotepadCore

/// State and actions of a window's find and replace bar.
final class FindModel: ObservableObject {
    @Published var pattern = "" { didSet { if oldValue != pattern { patternDidChange() } } }
    @Published var replacement = ""
    @Published var options: SearchOptions {
        didSet {
            Preferences.shared.searchOptions = options
            if oldValue != options { patternDidChange() }
        }
    }
    @Published private(set) var message = ""
    @Published private(set) var isError = false
    @Published private(set) var matchCount: Int?

    weak var owner: WindowModel?
    private var highlightedTabID: UUID?
    private var highlightWork: DispatchWorkItem?
    static let highlightLimit = 5_000

    init() {
        options = Preferences.shared.searchOptions
    }

    private var tab: TabModel? { owner?.selectedTab }

    private func makeEngine() -> SearchEngine? {
        guard !pattern.isEmpty else {
            message = ""
            isError = false
            return nil
        }
        do {
            let engine = try SearchEngine(pattern: pattern, options: options)
            isError = false
            return engine
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? "Invalid search"
            isError = true
            return nil
        }
    }

    // MARK: Actions

    @discardableResult
    func findNext(direction: SearchDirection = .forward) -> Bool {
        if owner?.isFindVisible == false, pattern.isEmpty {
            owner?.showFind(replace: false)
            return false
        }
        guard let tab, let engine = makeEngine() else { return false }
        let text = tab.textStorage.string as NSString
        guard let match = engine.find(in: text, from: tab.textView.selectedRange(), direction: direction) else {
            message =
                options.wrapAround ? "No results" : (direction == .forward ? "End of document reached" : "Beginning of document reached")
            NSSound.beep()
            return false
        }
        tab.select(match.range)
        if match.wrapped {
            message = direction == .forward ? "Wrapped to the beginning" : "Wrapped to the end"
        } else {
            message = countLabel(engine: engine, text: text, current: match.range)
        }
        return true
    }

    /// Replaces the current match (if the selection is one) and finds the next.
    func replace() {
        guard let tab, let engine = makeEngine() else { return }
        let text = tab.textStorage.string as NSString
        let selection = tab.textView.selectedRange()
        if let replacementText = engine.replacement(forSelection: selection, in: text, template: replacement) {
            tab.replace(selection, with: replacementText)
        }
        findNext(direction: .forward)
        scheduleHighlights()
    }

    func replaceAll() {
        guard let tab, let engine = makeEngine() else { return }
        let text = tab.textStorage.string as NSString
        let result = engine.replaceAll(in: text, template: replacement)
        guard result.count > 0 else {
            message = "No results"
            return
        }
        let selection = tab.textView.selectedRange()
        tab.replace(NSRange(location: 0, length: text.length), with: result.text)
        let length = tab.textStorage.length
        tab.select(NSRange(location: min(selection.location, length), length: 0))
        message = result.count == 1 ? "Replaced 1 occurrence" : "Replaced \(result.count) occurrences"
        scheduleHighlights()
    }

    // MARK: Highlights

    private func patternDidChange() {
        message = ""
        scheduleHighlights()
    }

    /// The text of `tab` changed: the highlights and the count are stale.
    func textDidChange(in tab: TabModel) {
        guard owner?.isFindVisible == true, tab.id == self.tab?.id else { return }
        message = ""
        scheduleHighlights()
    }

    private func scheduleHighlights() {
        highlightWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.refreshHighlights() }
        highlightWork = work
        // Counting matches in a large document takes a moment, so wait for a
        // pause in typing.
        let large = (tab?.textStorage.length ?? 0) > 2_000_000
        DispatchQueue.main.asyncAfter(deadline: .now() + (large ? 0.6 : 0.15), execute: work)
    }

    /// Highlights every match in the visible tab, as Notepad does.
    func refreshHighlights() {
        clearHighlights()
        guard owner?.isFindVisible == true, let tab, let engine = makeEngine() else {
            matchCount = nil
            return
        }
        let text = tab.textStorage.string as NSString
        let ranges = engine.allMatches(in: text, limit: Self.highlightLimit)
        matchCount = ranges.count
        // Keep a message an action just set, such as "Replaced 3 occurrences".
        if message.isEmpty {
            message =
                ranges.isEmpty
                ? "No results"
                : ranges.count >= Self.highlightLimit
                    ? "\(Self.highlightLimit)+ results" : ranges.count == 1 ? "1 result" : "\(ranges.count) results"
        }
        guard let layout = tab.textView.textLayoutManager, let content = layout.textContentManager else { return }
        let color = NSColor.findHighlightColor.withAlphaComponent(0.45)
        for range in ranges {
            guard let textRange = Self.textRange(for: range, in: content) else { continue }
            layout.addRenderingAttribute(.backgroundColor, value: color, for: textRange)
        }
        highlightedTabID = tab.id
    }

    func clearHighlights() {
        guard let id = highlightedTabID, let tab = owner?.tab(withID: id),
            let layout = tab.textView.textLayoutManager
        else { return }
        layout.removeRenderingAttribute(.backgroundColor, for: layout.documentRange)
        highlightedTabID = nil
    }

    static func textRange(for range: NSRange, in content: NSTextContentManager) -> NSTextRange? {
        let start = content.documentRange.location
        guard let from = content.location(start, offsetBy: range.location),
            let to = content.location(from, offsetBy: range.length)
        else { return nil }
        return NSTextRange(location: from, end: to)
    }

    private func countLabel(engine: SearchEngine, text: NSString, current: NSRange) -> String {
        let ranges = engine.allMatches(in: text, limit: Self.highlightLimit)
        guard let index = ranges.firstIndex(of: current) else { return "" }
        return "\(index + 1) of \(ranges.count >= Self.highlightLimit ? "\(Self.highlightLimit)+" : "\(ranges.count)")"
    }
}
