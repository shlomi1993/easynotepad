import AppKit
import Combine
import NotepadCore
import UniformTypeIdentifiers

/// App-wide state: windows, file operations, session, and direction routing.
final class AppModel: ObservableObject {
    static let shared = AppModel()

    let preferences: Preferences
    @Published private(set) var windows: [WindowController] = []
    @Published private(set) var activeWindow: WindowController?
    @Published private(set) var recentFiles: RecentFiles

    let sessionStore: SessionStore
    let chordMonitor = ChordMonitor()
    let inputSources = InputSourceSwitcher()

    private var hasLaunched = false
    private var pendingURLs: [URL] = []
    private var sessionSaveWork: DispatchWorkItem?
    private let sessionQueue = DispatchQueue(label: "io.github.shlomi1993.Notepad.session", qos: .utility)
    private var activeWindowObserver: AnyCancellable?
    private var cancellables: Set<AnyCancellable> = []
    private var keyMonitor: Any?
    private var isTerminating = false

    var activeModel: WindowModel? { activeWindow?.model }
    var activeTab: TabModel? { activeModel?.selectedTab }
    var sessionEnabled: Bool { !LaunchOptions.isRunningUnitTests }

    init(preferences: Preferences = .shared) {
        self.preferences = preferences
        let directory =
            LaunchOptions.isUITesting
            ? FileManager.default.temporaryDirectory.appendingPathComponent("uitest-session-\(UUID().uuidString)")
            : SessionStore.defaultDirectory()
        sessionStore = SessionStore(directory: directory)
        let data = preferences.defaults.data(forKey: "np.recentFiles")
        recentFiles = data.flatMap { try? JSONDecoder().decode(RecentFiles.self, from: $0) } ?? RecentFiles()
    }

    // MARK: Launch

    func launch() {
        guard !hasLaunched else { return }
        hasLaunched = true
        applyTheme()
        observePreferences()
        configureChords()
        installKeyMonitor()
        guard !LaunchOptions.isRunningUnitTests else { return }
        let restored = preferences.startup == .continueSession && restoreSession()
        if !restored {
            sessionStore.clear()
            if pendingURLs.isEmpty { newWindow() }
        }
        if !pendingURLs.isEmpty {
            let urls = pendingURLs
            pendingURLs.removeAll()
            open(urls: urls, preferredWindow: nil)
        }
        if windows.isEmpty { newWindow() }
    }

    private func observePreferences() {
        preferences.$theme.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.applyTheme() } }.store(in: &cancellables)
        preferences.$chordsEnabled.sink { [weak self] in self?.chordMonitor.isEnabled = $0 }.store(in: &cancellables)
        preferences.$chordMatching.sink { [weak self] in self?.chordMonitor.matching = $0 }.store(in: &cancellables)
        preferences.$rightOptionAsControl.sink { [weak self] in self?.chordMonitor.rightOptionIsControl = $0 }.store(in: &cancellables)
        preferences.$directionFollowsKeyboard.sink { [weak self] enabled in
            guard let self else { return }
            if enabled { self.inputSources.startObserving() } else { self.inputSources.stopObserving() }
        }.store(in: &cancellables)
        inputSources.onUserChangedSource = { [weak self] direction in
            guard let self, self.preferences.directionFollowsKeyboard else { return }
            self.activeTab?.setDirection(direction)
        }
    }

    func applyTheme() {
        NSApp.appearance = preferences.theme.appearance
    }

    private func configureChords() {
        chordMonitor.onChord = { [weak self] direction, window in
            guard let self, let window, let controller = self.controller(for: window) else { return }
            controller.model.selectedTab?.setDirection(direction)
        }
        chordMonitor.start()
    }

    /// F3 / Shift+F3 for Find Next / Previous, as in Notepad (the menu items
    /// carry ⌘G / ⇧⌘G).
    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let model = self.activeModel, event.window === model.window else { return event }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.function, .numericPad, .capsLock])
            // ⌘= zooms in too (the menu shows ⌘+).
            if event.keyCode == 24, flags == .command, let tab = model.selectedTab {
                tab.setZoom(tab.zoom.zoomedIn())
                return nil
            }
            guard event.keyCode == 99 /* F3 */ else { return event }
            guard flags.isEmpty || flags == .shift else { return event }
            model.find.findNext(direction: flags == .shift ? .backward : .forward)
            return nil
        }
    }

    // MARK: Windows

    @discardableResult
    func newWindow(model: WindowModel = WindowModel(), frame: NSRect? = nil, addEmptyTab: Bool = true) -> WindowController {
        if addEmptyTab && model.tabs.isEmpty { model.addTab(TabModel()) }
        let controller = WindowController(model: model, frame: frame)
        if frame == nil, let anchor = activeWindow?.window?.frame {
            controller.window?.setFrameTopLeftPoint(NSPoint(x: anchor.minX + 24, y: anchor.maxY - 24))
        }
        windows.append(controller)
        controller.showWindow(nil)
        model.updateWindowTitle()
        windowDidBecomeKey(controller)
        DispatchQueue.main.async { model.focusEditor() }
        scheduleSessionSave()
        return controller
    }

    func controller(for window: NSWindow) -> WindowController? {
        windows.first { $0.window === window }
    }

    func windowDidBecomeKey(_ controller: WindowController) {
        guard activeWindow !== controller else { return }
        activeWindow = controller
        activeWindowObserver = controller.model.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        activeTabDidChange()
    }

    func activeTabDidChange() {
        objectWillChange.send()
    }

    func windowShouldClose(_ controller: WindowController) -> Bool {
        if isTerminating { return true }
        if windows.count == 1 {
            // Closing the last window quits, as on Windows; the session keeps
            // the window's tabs.
            NSApp.terminate(nil)
            return false
        }
        // Closing one of several windows drops its tabs from the session, so
        // unsaved changes need a decision.
        for tab in controller.model.tabs where tab.isDirty {
            controller.model.select(tab)
            guard confirmClose(tab) else { return false }
        }
        return true
    }

    func windowWillClose(_ controller: WindowController) {
        windows.removeAll { $0 === controller }
        if activeWindow === controller {
            activeWindow = nil
            activeWindowObserver = nil
            if let next = windows.last { windowDidBecomeKey(next) }
        }
        scheduleSessionSave()
    }

    // MARK: Tabs

    func newTab() {
        guard let model = activeModel else {
            newWindow()
            return
        }
        model.addTab(TabModel())
        DispatchQueue.main.async { model.focusEditor() }
    }

    func closeTab(_ tab: TabModel? = nil) {
        guard let tab = tab ?? activeTab, let model = tab.owner else { return }
        if tab.isDirty {
            model.select(tab)
            guard confirmClose(tab) else { return }
        }
        if model.tabs.count == 1 {
            // Closing the last tab closes the window, as in Notepad.
            if windows.count == 1 {
                model.removeTab(tab)
                model.addTab(TabModel())
                NSApp.terminate(nil)
            } else {
                isTerminating = true
                model.window?.close()
                isTerminating = false
            }
            return
        }
        model.removeTab(tab)
        DispatchQueue.main.async { model.focusEditor() }
    }

    func closeOtherTabs(than tab: TabModel) {
        guard let model = tab.owner else { return }
        for other in model.tabs where other.id != tab.id {
            if other.isDirty {
                model.select(other)
                guard confirmClose(other) else { return }
            }
            model.removeTab(other)
        }
        model.select(tab)
    }

    func closeTabsToTheRight(of tab: TabModel) {
        guard let model = tab.owner, let index = model.tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        for other in model.tabs[(index + 1)...] {
            if other.isDirty {
                model.select(other)
                guard confirmClose(other) else { return }
            }
            model.removeTab(other)
        }
        model.select(tab)
    }

    func closeWindow() {
        activeWindow?.window?.performClose(nil)
    }

    /// Asks to save a dirty tab. Returns false if the user cancelled.
    func confirmClose(_ tab: TabModel) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Do you want to save changes to \(tab.displayName)?"
        alert.informativeText = "Your changes will be lost if you don’t save them."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Don’t Save")
        alert.addButton(withTitle: "Cancel")
        switch alert.runModal() {
        case .alertFirstButtonReturn: return save(tab)
        case .alertSecondButtonReturn: return true
        default: return false
        }
    }

    // MARK: Opening

    func openDocument() {
        if let url = LaunchOptions.uiTestOpenURL {
            open(urls: [url], preferredWindow: activeWindow?.window)
            return
        }
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.text, .plainText, .data]
        panel.allowsOtherFileTypes = true
        panel.message = "Choose text files to open"
        let accessory = EncodingAccessory(includeAutoDetect: true)
        panel.accessoryView = accessory.view
        panel.isAccessoryViewDisclosed = true
        guard panel.runModal() == .OK else { return }
        open(urls: panel.urls, preferredWindow: activeWindow?.window, encoding: accessory.selectedEncoding)
    }

    func open(urls: [URL], preferredWindow: NSWindow?, encoding: TextEncoding? = nil) {
        guard hasLaunched else {
            pendingURLs.append(contentsOf: urls)
            return
        }
        for url in urls {
            open(url: url, preferredWindow: preferredWindow, encoding: encoding)
        }
    }

    private func open(url: URL, preferredWindow: NSWindow?, encoding: TextEncoding?) {
        let standardized = url.standardizedFileURL
        // Already open: select it, and reopen it if another encoding was chosen.
        for controller in windows {
            if let tab = controller.model.tabs.first(where: { $0.fileURL?.standardizedFileURL == standardized }) {
                controller.model.select(tab)
                controller.showWindow(nil)
                if let encoding, encoding != tab.encoding { reopen(tab, with: encoding) }
                return
            }
        }
        let decoded: DecodedText
        let modified: Date?
        do {
            (decoded, modified) = try FileAccess.read(standardized, encoding: encoding, defaultLineEnding: preferences.defaultLineEnding)
        } catch {
            presentError(error)
            return
        }
        let model: WindowModel
        if preferences.openFilesIn == .newWindow && preferredWindow == nil && !windows.isEmpty {
            model = newWindow(addEmptyTab: false).model
        } else if let window = preferredWindow, let controller = controller(for: window) {
            model = controller.model
        } else if let active = activeModel {
            model = active
        } else {
            model = newWindow(addEmptyTab: false).model
        }
        let tab: TabModel
        if let current = model.selectedTab, current.isUntitledAndEmpty {
            tab = current  // Reuse a fresh empty tab, as Notepad does.
        } else {
            tab = model.addTab(TabModel())
        }
        tab.load(decoded, from: standardized, modificationDate: modified)
        model.select(tab)
        model.updateWindowTitle()
        noteRecent(standardized, bookmark: tab.fileBookmark)
        if decoded.hadDecodingErrors {
            showInfo(
                "Some characters couldn’t be read as \(decoded.encoding.displayName) and were replaced.",
                detail: "Use the encoding menu in the status bar to reopen the file with another encoding.")
        }
        DispatchQueue.main.async { model.focusEditor() }
    }

    func openRecent(_ file: RecentFile) {
        var url = URL(fileURLWithPath: file.path)
        if let bookmark = file.bookmark, let resolved = FileAccess.resolve(bookmark: bookmark) { url = resolved.url }
        guard FileAccess.exists(url) else {
            recentFiles.remove(path: file.path)
            storeRecentFiles()
            showInfo("“\(file.displayName)” can’t be found.", detail: "It was removed from the recent files list.")
            return
        }
        open(urls: [url], preferredWindow: activeWindow?.window)
    }

    func clearRecentFiles() {
        recentFiles.clear()
        storeRecentFiles()
    }

    private func noteRecent(_ url: URL, bookmark: Data?) {
        recentFiles.add(RecentFile(path: url.path, bookmark: bookmark))
        storeRecentFiles()
        NSDocumentController.shared.noteNewRecentDocumentURL(url)
    }

    private func storeRecentFiles() {
        preferences.defaults.set(try? JSONEncoder().encode(recentFiles), forKey: "np.recentFiles")
    }

    /// Re-reads the tab's file with another encoding.
    func reopen(_ tab: TabModel, with encoding: TextEncoding) {
        guard let url = tab.fileURL else { return }
        if tab.isDirty {
            let alert = NSAlert()
            alert.messageText = "Reopen “\(tab.displayName)” with \(encoding.displayName)?"
            alert.informativeText = "Your unsaved changes will be lost."
            alert.addButton(withTitle: "Reopen")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        do {
            let (decoded, modified) = try FileAccess.read(url, encoding: encoding, defaultLineEnding: preferences.defaultLineEnding)
            tab.load(decoded, from: url, modificationDate: modified, bookmark: tab.fileBookmark)
            tab.owner?.tabDidChange(tab)
        } catch {
            presentError(error)
        }
    }

    // MARK: Saving

    @discardableResult
    func save(_ tab: TabModel? = nil) -> Bool {
        guard let tab = tab ?? activeTab else { return false }
        guard let url = tab.fileURL else { return saveAs(tab) }
        return write(tab, to: url)
    }

    @discardableResult
    func saveAs(_ tab: TabModel? = nil) -> Bool {
        guard let tab = tab ?? activeTab else { return false }
        if let url = LaunchOptions.uiTestSaveURL {
            return write(tab, to: url)
        }
        let panel = NSSavePanel()
        panel.nameFieldStringValue =
            tab.fileURL?.lastPathComponent ?? (tab.displayName.hasSuffix(".txt") ? tab.displayName : "\(tab.displayName).txt")
        panel.allowedContentTypes = [.plainText]
        panel.allowsOtherFileTypes = true
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        let accessory = EncodingAccessory(includeAutoDetect: false, selected: tab.encoding)
        panel.accessoryView = accessory.view
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        if let encoding = accessory.selectedEncoding { tab.encoding = encoding }
        return write(tab, to: url)
    }

    func saveAll() {
        for controller in windows {
            for tab in controller.model.tabs where tab.isDirty || tab.fileURL == nil && tab.textStorage.length > 0 {
                controller.model.select(tab)
                guard save(tab) else { return }
            }
        }
    }

    private func write(_ tab: TabModel, to url: URL) -> Bool {
        let data: Data
        do {
            data = try tab.encodedData()
        } catch let error as TextCodecError {
            let alert = NSAlert()
            alert.messageText = error.errorDescription ?? "The file couldn’t be saved."
            alert.informativeText = "Save it as UTF-8 instead? UTF-8 can hold every character."
            alert.addButton(withTitle: "Save as UTF-8")
            alert.addButton(withTitle: "Cancel")
            guard alert.runModal() == .alertFirstButtonReturn else { return false }
            tab.encoding = .utf8
            return write(tab, to: url)
        } catch {
            presentError(error)
            return false
        }
        do {
            let modified = try FileAccess.write(data, to: url)
            tab.didSave(to: url, modificationDate: modified)
            noteRecent(url, bookmark: tab.fileBookmark)
            scheduleSessionSave()
            return true
        } catch {
            presentError(error)
            return false
        }
    }

    // MARK: Direction

    /// Routes a direction command to the active tab.
    func applyDirection(_ command: DirectionCommand) {
        activeTab?.apply(command)
    }

    func directionDidChange(_ direction: WritingDirection, in tab: TabModel) {
        if preferences.switchKeyboardWithDirection, tab.id == activeTab?.id {
            inputSources.select(for: direction)
        }
        scheduleSessionSave()
    }

    func toggleDirectionMode() {
        preferences.directionMode = preferences.directionMode == .document ? .autoPerParagraph : .document
    }

    // MARK: Font panel

    func showFontPanel() {
        let manager = NSFontManager.shared
        manager.target = FontPanelTarget.shared
        manager.setSelectedFont(preferences.editorFont, isMultiple: false)
        manager.orderFrontFontPanel(nil)
    }

    // MARK: Printing

    func printActiveTab() {
        guard let tab = activeTab, let window = activeWindow?.window else { return }
        Printing.print(tab: tab, window: window)
    }

    func runPageSetup() {
        guard let window = activeWindow?.window else { return }
        let layout = NSPageLayout()
        layout.addAccessoryController(PageSetupAccessory(preferences: preferences))
        layout.beginSheet(using: NSPrintInfo.shared, on: window, completionHandler: nil)
    }

    // MARK: Session

    func scheduleSessionSave() {
        guard sessionEnabled, hasLaunched, !isTerminating else { return }
        sessionSaveWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.writeSession(synchronously: false) }
        sessionSaveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }

    func makeSnapshot() -> (SessionSnapshot, [UUID: String]) {
        var snapshot = SessionSnapshot()
        var texts: [UUID: String] = [:]
        for controller in windows {
            let model = controller.model
            snapshot.windows.append(
                WindowSnapshot(
                    id: model.id, tabIDs: model.tabs.map(\.id), selectedTabID: model.selectedTabID, frame: controller.frameSnapshot))
            for tab in model.tabs {
                let tabSnapshot = tab.snapshot()
                snapshot.tabs.append(tabSnapshot)
                if tabSnapshot.needsStoredText && tab.textChangedSinceSessionWrite {
                    texts[tab.id] = String(tab.text)
                    tab.textChangedSinceSessionWrite = false
                }
            }
        }
        return (snapshot, texts)
    }

    func writeSession(synchronously: Bool) {
        guard sessionEnabled else { return }
        sessionSaveWork?.cancel()
        let (snapshot, texts) = makeSnapshot()
        let store = sessionStore
        let job = {
            do {
                try store.write(snapshot, texts: texts)
            } catch {
                Log.session.error("session write failed: \(error.localizedDescription, privacy: .public)")
                // The texts were not stored: write them again next time.
                let ids = Set(texts.keys)
                DispatchQueue.main.async { [weak self] in
                    for tab in self?.windows.flatMap(\.model.tabs) ?? [] where ids.contains(tab.id) {
                        tab.textChangedSinceSessionWrite = true
                    }
                }
            }
        }
        if synchronously { sessionQueue.sync(execute: job) } else { sessionQueue.async(execute: job) }
    }

    /// Restores windows and tabs. Returns false if there was nothing to restore.
    @discardableResult
    func restoreSession() -> Bool {
        guard let (snapshot, texts) = sessionStore.load(), !snapshot.isEmpty else { return false }
        for windowSnapshot in snapshot.windows where !windowSnapshot.tabIDs.isEmpty {
            let model = WindowModel(id: windowSnapshot.id)
            for id in windowSnapshot.tabIDs {
                guard let tabSnapshot = snapshot.tab(withID: id) else { continue }
                model.addTab(restoreTab(tabSnapshot, text: texts[id]), select: false)
            }
            guard !model.tabs.isEmpty else { continue }
            model.selectedTabID = windowSnapshot.selectedTabID.flatMap { model.tab(withID: $0)?.id } ?? model.tabs.first?.id
            let frame = windowSnapshot.frame.map { NSRect(x: $0.x, y: $0.y, width: $0.width, height: $0.height) }
            newWindow(model: model, frame: frame.flatMap(visibleFrame), addEmptyTab: false)
        }
        return !windows.isEmpty
    }

    private func visibleFrame(_ frame: NSRect) -> NSRect? {
        NSScreen.screens.contains { $0.visibleFrame.intersects(frame) } ? frame : nil
    }

    private func restoreTab(_ snapshot: TabSnapshot, text: String?) -> TabModel {
        let tab = TabModel(id: snapshot.id, direction: snapshot.direction, encoding: snapshot.encoding)
        var url: URL?
        var bookmark = snapshot.fileBookmark
        if let stored = snapshot.fileBookmark, let resolved = FileAccess.resolve(bookmark: stored) {
            url = resolved.url
            bookmark = resolved.bookmark
        }
        if url == nil, let path = snapshot.filePath, FileManager.default.isReadableFile(atPath: path) {
            url = URL(fileURLWithPath: path)
        }
        if snapshot.isDirty || snapshot.filePath == nil {
            // Unsaved work wins over the file on disk, as in Notepad.
            tab.restoreMetadata(from: snapshot)
            tab.setText(text ?? "", dirty: snapshot.isDirty)
            if let url { tab.attach(url: url, bookmark: bookmark) }
        } else if let url,
            let (decoded, modified) = try? FileAccess.read(url, encoding: snapshot.encoding, defaultLineEnding: snapshot.lineEnding)
        {
            tab.load(decoded, from: url, modificationDate: modified, bookmark: bookmark)
            tab.setZoom(Zoom(percent: snapshot.zoomPercent))
        } else {
            // The file is gone: keep the tab, empty and unsaved.
            tab.restoreMetadata(from: snapshot)
            tab.setText(text ?? "", dirty: true)
        }
        tab.setDirection(snapshot.direction, announce: false)
        let length = tab.textStorage.length
        let location = min(snapshot.selectionLocation, length)
        tab.textView.setSelectedRange(NSRange(location: location, length: min(snapshot.selectionLength, length - location)))
        tab.textView.scrollRangeToVisible(tab.textView.selectedRange())
        return tab
    }

    // MARK: Termination

    func shouldTerminate() -> NSApplication.TerminateReply {
        if preferences.startup == .continueSession || !sessionEnabled {
            writeSession(synchronously: true)
            isTerminating = true
            return .terminateNow
        }
        for controller in windows {
            for tab in controller.model.tabs where tab.isDirty {
                controller.model.select(tab)
                controller.showWindow(nil)
                guard confirmClose(tab) else { return .terminateCancel }
            }
        }
        isTerminating = true
        sessionStore.clear()
        return .terminateNow
    }

    // MARK: Alerts

    func presentError(_ error: Error) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        if let window = activeWindow?.window {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    }

    func showInfo(_ message: String, detail: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        if let window = activeWindow?.window {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    }
}

/// Receives font panel changes and stores them in preferences.
final class FontPanelTarget: NSObject {
    static let shared = FontPanelTarget()

    @objc func changeFont(_ sender: Any?) {
        guard let manager = sender as? NSFontManager else { return }
        let converted = manager.convert(Preferences.shared.editorFont)
        let isSystemMono = converted.fontName.hasPrefix(".")
        Preferences.shared.fontName = isSystemMono ? nil : converted.fontName
        Preferences.shared.fontSize = Double(converted.pointSize)
    }

    @objc func validModesForFontPanel(_ fontPanel: NSFontPanel) -> NSFontPanel.ModeMask {
        [.face, .size, .collection]
    }
}

/// An encoding pop-up for open and save panels.
final class EncodingAccessory {
    let view: NSView
    private let popup: NSPopUpButton
    private let includeAutoDetect: Bool

    init(includeAutoDetect: Bool, selected: TextEncoding? = nil) {
        self.includeAutoDetect = includeAutoDetect
        popup = NSPopUpButton(frame: .zero, pullsDown: false)
        if includeAutoDetect { popup.addItem(withTitle: "Automatically detect") }
        for encoding in TextEncoding.pickerOrder { popup.addItem(withTitle: encoding.displayName) }
        if let selected, let index = TextEncoding.pickerOrder.firstIndex(of: selected) {
            popup.selectItem(at: index + (includeAutoDetect ? 1 : 0))
        }
        let label = NSTextField(labelWithString: "Encoding:")
        let stack = NSStackView(views: [label, popup])
        stack.orientation = .horizontal
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        stack.setAccessibilityIdentifier("encoding-accessory")
        view = stack
    }

    var selectedEncoding: TextEncoding? {
        let index = popup.indexOfSelectedItem - (includeAutoDetect ? 1 : 0)
        return TextEncoding.pickerOrder.indices.contains(index) ? TextEncoding.pickerOrder[index] : nil
    }
}
