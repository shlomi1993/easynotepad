import AppKit
import Combine
import NotepadCore

/// Fast-changing status shown in the status bar, kept apart from `TabModel`
/// so caret moves don't re-render menus and tabs.
final class TabStatus: ObservableObject {
    @Published var caret = LineColumn(line: 1, column: 1)
    @Published var characters = "0 characters"
    /// Direction of the paragraph at the caret (differs from the document
    /// direction only in auto mode).
    @Published var paragraphDirection: WritingDirection = .leftToRight
}

/// One tab: a document with its own text storage, text view, undo stack,
/// encoding, line ending, and writing direction.
final class TabModel: NSObject, ObservableObject, Identifiable {
    let id: UUID
    @Published private(set) var fileURL: URL?
    @Published private(set) var displayName: String
    @Published private(set) var isDirty = false
    @Published var encoding: TextEncoding
    @Published var lineEnding: LineEnding
    @Published private(set) var direction: WritingDirection
    @Published private(set) var zoom = Zoom.actualSize
    @Published private(set) var isLoading = false
    /// Set if the file mixed line endings; saving normalises them.
    @Published private(set) var hadMixedLineEndings = false

    let status = TabStatus()
    weak var owner: WindowModel?

    let textView: EditorTextView
    let scrollView: EditorScrollView
    let undoManager = UndoManager()
    var textStorage: NSTextStorage { textView.textStorage! }

    private(set) var fileBookmark: Data?
    private(set) var fileModificationDate: Date?
    private var accessingURL: URL?
    private(set) var lineIndex = LineIndex()
    private var suppressDirty = false
    private var statusUpdateScheduled = false
    /// True when the text changed since the session last stored it.
    var textChangedSinceSessionWrite = true
    private let preferences: Preferences
    private var cancellables: Set<AnyCancellable> = []

    var text: String { textStorage.string }
    var isUntitledAndEmpty: Bool { fileURL == nil && !isDirty && textStorage.length == 0 }

    init(id: UUID = UUID(), direction: WritingDirection? = nil, encoding: TextEncoding? = nil, preferences: Preferences = .shared) {
        self.id = id
        self.preferences = preferences
        self.direction = direction ?? preferences.defaultDirection
        self.encoding = encoding ?? preferences.defaultEncoding
        self.lineEnding = preferences.defaultLineEnding
        self.displayName = "Untitled"

        scrollView = EditorScrollView()
        textView = EditorTextView(usingTextLayoutManager: true)
        super.init()
        configureViews()
        observePreferences()
        applyDirection(announce: false)
    }

    deinit {
        accessingURL?.stopAccessingSecurityScopedResource()
    }

    // MARK: Setup

    private func configureViews() {
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = true
        scrollView.backgroundColor = .textBackgroundColor
        scrollView.onZoom = { [weak self] steps in
            guard let self else { return }
            self.setZoom(steps > 0 ? self.zoom.zoomedIn() : self.zoom.zoomedOut())
        }

        let tv = textView
        tv.tab = self
        tv.observeTextKitFallback()
        tv.minSize = .zero
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.autoresizingMask = [.width]
        tv.isRichText = false
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.usesFindBar = false
        tv.usesFindPanel = false
        tv.usesFontPanel = false
        tv.usesRuler = false
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticLinkDetectionEnabled = false
        tv.isAutomaticDataDetectionEnabled = false
        tv.smartInsertDeleteEnabled = false
        tv.isGrammarCheckingEnabled = false
        tv.isContinuousSpellCheckingEnabled = preferences.spellCheck
        tv.isAutomaticSpellingCorrectionEnabled = preferences.autocorrect
        tv.isAutomaticTextCompletionEnabled = false
        if #available(macOS 15.0, *) {
            tv.writingToolsBehavior = .none  // no AI features
        }
        tv.textContainerInset = NSSize(width: 4, height: 6)
        tv.drawsBackground = true
        tv.backgroundColor = .textBackgroundColor
        tv.textColor = .textColor
        tv.insertionPointColor = .textColor
        tv.delegate = self
        tv.textStorage?.delegate = self
        tv.setAccessibilityLabel("Text editor")
        tv.setAccessibilityIdentifier("editor")
        scrollView.documentView = tv
        applyFont()
        applyWordWrap(preferences.wordWrap)
    }

    private func observePreferences() {
        preferences.$wordWrap.dropFirst().sink { [weak self] in self?.applyWordWrap($0) }.store(in: &cancellables)
        preferences.$fontName.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.applyFont() } }.store(in: &cancellables)
        preferences.$fontSize.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.applyFont() } }.store(in: &cancellables)
        preferences.$spellCheck.dropFirst().sink { [weak self] in self?.textView.isContinuousSpellCheckingEnabled = $0 }.store(
            in: &cancellables)
        preferences.$autocorrect.dropFirst().sink { [weak self] in self?.textView.isAutomaticSpellingCorrectionEnabled = $0 }.store(
            in: &cancellables)
        preferences.$showControlCharacters.sink { [weak self] in self?.textView.showsControlCharacters = $0 }.store(in: &cancellables)
        preferences.$directionMode.dropFirst().sink { [weak self] _ in
            DispatchQueue.main.async { self?.applyDirection(announce: false) }
        }.store(in: &cancellables)
    }

    // MARK: Attributes

    var baseAttributes: [NSAttributedString.Key: Any] {
        [
            .font: currentFont,
            .foregroundColor: NSColor.textColor,
            .paragraphStyle: DirectionStyler.paragraphStyle(for: direction),
        ]
    }

    var currentFont: NSFont {
        let base = preferences.editorFont
        return NSFont(descriptor: base.fontDescriptor, size: CGFloat(zoom.scaled(Double(base.pointSize)))) ?? base
    }

    private func applyFont() {
        let font = currentFont
        textView.font = font
        var typing = textView.typingAttributes
        typing[.font] = font
        typing[.foregroundColor] = NSColor.textColor
        textView.typingAttributes = typing
        if textStorage.length > 0 {
            withoutDirtying {
                textStorage.beginEditing()
                textStorage.addAttribute(.font, value: font, range: NSRange(location: 0, length: textStorage.length))
                textStorage.endEditing()
            }
        }
    }

    func applyWordWrap(_ wrap: Bool) {
        guard let container = textView.textContainer else { return }
        scrollView.hasHorizontalScroller = !wrap
        textView.isHorizontallyResizable = !wrap
        container.widthTracksTextView = wrap
        if wrap {
            textView.autoresizingMask = [.width]
            let width = scrollView.contentSize.width
            textView.frame.size.width = width
            container.size = NSSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        } else {
            textView.autoresizingMask = []
            container.size = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        }
        textView.needsLayout = true
        textView.needsDisplay = true
    }

    // MARK: Zoom

    func setZoom(_ newZoom: Zoom) {
        guard newZoom != zoom else { return }
        zoom = newZoom
        applyFont()
        owner?.tabDidChange(self)
    }

    // MARK: Direction

    /// Applies a direction command from any control: chord, menu, shortcut,
    /// status bar, toolbar, or context menu.
    func apply(_ command: DirectionCommand) {
        setDirection(command.apply(to: direction))
    }

    func setDirection(_ newDirection: WritingDirection, announce: Bool = true) {
        let changed = newDirection != direction
        direction = newDirection
        applyDirection(announce: announce && changed)
        if changed {
            owner?.tabDidChange(self)
            AppModel.shared.directionDidChange(newDirection, in: self)
        }
    }

    /// Restyles all paragraphs and the typing attributes for the current
    /// direction and mode. The caret, alignment, and flow update at once.
    private func applyDirection(announce: Bool) {
        let style = DirectionStyler.paragraphStyle(for: direction)
        withoutDirtying {
            DirectionStyler.applyAll(to: textStorage, document: direction, mode: preferences.directionMode)
        }
        textView.defaultParagraphStyle = style
        var typing = textView.typingAttributes
        typing[.paragraphStyle] = style
        textView.typingAttributes = typing
        if preferences.directionMode == .document {
            // Keeps NSText's own notion in sync (affects empty documents).
            textView.baseWritingDirection = direction.nsWritingDirection
        }
        textView.needsDisplay = true
        textView.updateInsertionPointStateAndRestartTimer(true)
        textView.scrollRangeToVisible(textView.selectedRange())
        scheduleStatusUpdate()
        if announce, preferences.announceDirectionChanges {
            Accessibility.announce(direction.displayName)
        }
    }

    // MARK: Content

    /// Replaces the whole text without touching undo or the dirty flag.
    func setText(_ text: String, dirty: Bool = false) {
        withoutDirtying {
            textStorage.beginEditing()
            textStorage.replaceCharacters(
                in: NSRange(location: 0, length: textStorage.length), with: NSAttributedString(string: text, attributes: baseAttributes))
            textStorage.endEditing()
        }
        undoManager.removeAllActions()
        lineIndex.rebuild(text: textStorage.string as NSString)
        isDirty = dirty
        textChangedSinceSessionWrite = true
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        applyDirection(announce: false)
        let large = textStorage.length > FileAccess.largeFileThreshold
        textView.isContinuousSpellCheckingEnabled = preferences.spellCheck && !large
        scheduleStatusUpdate()
    }

    /// Loads a decoded file into this tab.
    func load(_ decoded: DecodedText, from url: URL?, modificationDate: Date?, bookmark: Data? = nil) {
        encoding = decoded.encoding
        lineEnding = decoded.lineEnding
        hadMixedLineEndings = decoded.hadMixedLineEndings
        setText(decoded.text)
        if let url { attach(url: url, bookmark: bookmark ?? FileAccess.bookmark(for: url)) }
        fileModificationDate = modificationDate
        if DateStamp.isLogDocument(decoded.text) {
            appendLogStamp()
        }
    }

    private func appendLogStamp() {
        let appendix = DateStamp.logAppendix(for: text)
        let end = NSRange(location: textStorage.length, length: 0)
        if textView.shouldChangeText(in: end, replacementString: appendix) {
            textStorage.replaceCharacters(in: end, with: NSAttributedString(string: appendix, attributes: baseAttributes))
            textView.didChangeText()
        }
        textView.setSelectedRange(NSRange(location: textStorage.length, length: 0))
        textView.scrollRangeToVisible(textView.selectedRange())
    }

    func attach(url: URL, bookmark: Data?) {
        if accessingURL != url {
            accessingURL?.stopAccessingSecurityScopedResource()
            accessingURL = url.startAccessingSecurityScopedResource() ? url : nil
        }
        fileURL = url
        fileBookmark = bookmark
        displayName = url.lastPathComponent
    }

    /// Restores from a session snapshot whose file is gone or untitled.
    func restoreMetadata(from snapshot: TabSnapshot) {
        encoding = snapshot.encoding
        lineEnding = snapshot.lineEnding
        displayName = snapshot.displayName
        fileBookmark = snapshot.fileBookmark
        fileModificationDate = snapshot.fileModificationDate
        zoom = Zoom(percent: snapshot.zoomPercent)
        applyFont()
        setDirection(snapshot.direction, announce: false)
    }

    func markDirty(_ dirty: Bool) {
        if isDirty != dirty { isDirty = dirty }
        owner?.tabDidChange(self)
    }

    func didSave(to url: URL, modificationDate: Date?) {
        attach(url: url, bookmark: FileAccess.bookmark(for: url) ?? fileBookmark)
        fileModificationDate = modificationDate
        hadMixedLineEndings = false
        isDirty = false
        textChangedSinceSessionWrite = true
        owner?.tabDidChange(self)
    }

    /// Changes the encoding used for saving; this is an edit.
    func changeEncoding(_ newEncoding: TextEncoding) {
        guard newEncoding != encoding else { return }
        encoding = newEncoding
        markDirty(true)
    }

    func changeLineEnding(_ newEnding: LineEnding) {
        guard newEnding != lineEnding else { return }
        lineEnding = newEnding
        markDirty(true)
    }

    func encodedData() throws -> Data {
        try TextCodec.encode(text, encoding: encoding, lineEnding: lineEnding)
    }

    func withoutDirtying(_ body: () -> Void) {
        let previous = suppressDirty
        suppressDirty = true
        body()
        suppressDirty = previous
    }

    // MARK: Editing helpers

    /// Replaces a range as a single undoable edit.
    func replace(_ range: NSRange, with string: String, selectAfter: Bool = false) {
        guard textView.shouldChangeText(in: range, replacementString: string) else { return }
        textStorage.replaceCharacters(in: range, with: NSAttributedString(string: string, attributes: baseAttributes))
        textView.didChangeText()
        let inserted = NSRange(location: range.location, length: (string as NSString).length)
        textView.setSelectedRange(selectAfter ? inserted : NSRange(location: NSMaxRange(inserted), length: 0))
    }

    /// Converts between a hexadecimal code and its character at the caret,
    /// like Alt+X in Word ("5d0" ↔ "א"). Returns false if there was nothing
    /// to convert.
    @discardableResult
    func convertUnicode() -> Bool {
        guard let edit = UnicodeConversion.edit(in: textStorage.string as NSString, selection: textView.selectedRange()) else {
            NSSound.beep()
            return false
        }
        replace(edit.range, with: edit.replacement)
        return true
    }

    func insertDateTime() {
        textView.insertText(DateStamp.string(), replacementRange: textView.selectedRange())
    }

    func select(_ range: NSRange) {
        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
    }

    func goToLine(_ line: Int) {
        let offset = lineIndex.offset(ofLine: line)
        select(NSRange(location: offset, length: 0))
        textView.window?.makeFirstResponder(textView)
    }

    var lineCount: Int { lineIndex.lineCount }

    // MARK: Status

    func scheduleStatusUpdate() {
        guard !statusUpdateScheduled else { return }
        statusUpdateScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.statusUpdateScheduled = false
            self.updateStatus()
        }
    }

    func updateStatus() {
        let selection = textView.selectedRange()
        let string = textStorage.string as NSString
        let caret = lineIndex.lineColumn(at: min(max(textView.caretLocation, selection.location), NSMaxRange(selection)))
        if status.caret != caret { status.caret = caret }
        let total = TextStatistics.characterCount(of: string)
        let selected = selection.length > 0 ? TextStatistics.characterCount(of: string, range: selection) : 0
        let label = TextStatistics.characterCountLabel(total: total, selected: selected)
        if status.characters != label { status.characters = label }
        let paragraph = DirectionStyler.paragraphDirection(at: selection.location, in: textStorage, fallback: direction)
        if status.paragraphDirection != paragraph { status.paragraphDirection = paragraph }
    }

    // MARK: Session

    func snapshot() -> TabSnapshot {
        let selection = textView.selectedRange()
        return TabSnapshot(
            id: id, fileBookmark: fileBookmark, filePath: fileURL?.path, displayName: displayName, encoding: encoding,
            lineEnding: lineEnding, direction: direction, isDirty: isDirty, selectionLocation: selection.location,
            selectionLength: selection.length, zoomPercent: zoom.percent, fileModificationDate: fileModificationDate)
    }
}

// MARK: - Delegates

extension TabModel: NSTextViewDelegate, NSTextStorageDelegate {
    func undoManager(for view: NSTextView) -> UndoManager? {
        undoManager
    }

    func textStorage(
        _ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions, range editedRange: NSRange,
        changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else { return }
        lineIndex.applyEdit(editedRange: editedRange, changeInLength: delta, newText: textStorage.string as NSString)
        DirectionStyler.applyEdited(range: editedRange, to: textStorage, document: direction, mode: preferences.directionMode)
        if !suppressDirty {
            textChangedSinceSessionWrite = true
            if !isDirty { isDirty = true }
            owner?.tabDidChange(self)
        }
        owner?.find.textDidChange(in: self)
        textView.controlCharactersDidChange()
        scheduleStatusUpdate()
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        scheduleStatusUpdate()
    }

    func textView(_ view: NSTextView, menu: NSMenu, for event: NSEvent, at charIndex: Int) -> NSMenu? {
        menu
    }
}
