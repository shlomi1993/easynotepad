import AppKit
import Combine
import NotepadCore

/// The tabs of one window and its transient UI state.
final class WindowModel: ObservableObject, Identifiable {
    let id: UUID
    @Published private(set) var tabs: [TabModel] = []
    @Published var selectedTabID: UUID? {
        didSet { if oldValue != selectedTabID { selectionDidChange() } }
    }
    @Published var isFindVisible = false
    @Published var isReplaceVisible = false
    @Published var isGoToVisible = false
    @Published var focusFindFieldToken = 0
    let find: FindModel
    weak var window: NSWindow?
    private var selectedTabObserver: AnyCancellable?

    init(id: UUID = UUID()) {
        self.id = id
        self.find = FindModel()
        find.owner = self
    }

    var selectedTab: TabModel? {
        tabs.first { $0.id == selectedTabID } ?? tabs.first
    }

    var selectedIndex: Int? {
        tabs.firstIndex { $0.id == selectedTabID }
    }

    // MARK: Tabs

    @discardableResult
    func addTab(_ tab: TabModel, select: Bool = true, at index: Int? = nil) -> TabModel {
        tab.owner = self
        if let index, index <= tabs.count {
            tabs.insert(tab, at: index)
        } else {
            tabs.append(tab)
        }
        if select || selectedTabID == nil { selectedTabID = tab.id }
        AppModel.shared.scheduleSessionSave()
        return tab
    }

    func removeTab(_ tab: TabModel) {
        guard let index = tabs.firstIndex(where: { $0.id == tab.id }) else { return }
        tabs.remove(at: index)
        if selectedTabID == tab.id {
            // Like Notepad and browsers: select the tab that took its place.
            selectedTabID = tabs.isEmpty ? nil : tabs[min(index, tabs.count - 1)].id
        }
        AppModel.shared.scheduleSessionSave()
    }

    func moveTab(from source: Int, to destination: Int) {
        guard tabs.indices.contains(source) else { return }
        let tab = tabs.remove(at: source)
        tabs.insert(tab, at: max(0, min(destination, tabs.count)))
        AppModel.shared.scheduleSessionSave()
    }

    func moveTab(id: UUID, before target: UUID?) {
        guard let source = tabs.firstIndex(where: { $0.id == id }) else { return }
        let tab = tabs.remove(at: source)
        let destination = target.flatMap { t in tabs.firstIndex { $0.id == t } } ?? tabs.count
        tabs.insert(tab, at: destination)
        AppModel.shared.scheduleSessionSave()
    }

    func select(_ tab: TabModel) {
        selectedTabID = tab.id
    }

    func selectNextTab(offset: Int) {
        guard !tabs.isEmpty, let index = selectedIndex else { return }
        let next = (index + offset + tabs.count) % tabs.count
        selectedTabID = tabs[next].id
    }

    func selectTab(number: Int) {
        guard !tabs.isEmpty else { return }
        // ⌘9 always selects the last tab, as in browsers.
        let index = number == 9 ? tabs.count - 1 : number - 1
        if tabs.indices.contains(index) { selectedTabID = tabs[index].id }
    }

    func tab(withID id: UUID) -> TabModel? {
        tabs.first { $0.id == id }
    }

    /// Called by tabs when something the chrome shows changed.
    func tabDidChange(_ tab: TabModel) {
        if tab.id == selectedTabID { updateWindowTitle() }
        AppModel.shared.scheduleSessionSave()
    }

    private func selectionDidChange() {
        selectedTabObserver = selectedTab?.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }
        updateWindowTitle()
        if isFindVisible { find.refreshHighlights() }
        AppModel.shared.activeTabDidChange()
        AppModel.shared.scheduleSessionSave()
    }

    func updateWindowTitle() {
        guard let window, let tab = selectedTab else { return }
        window.title = tab.displayName
        window.representedURL = tab.fileURL
        window.isDocumentEdited = tabs.contains { $0.isDirty }
    }

    // MARK: Find and Go To

    func showFind(replace: Bool) {
        if let tab = selectedTab {
            let selection = tab.textView.selectedRange()
            if selection.length > 0, selection.length < 500 {
                find.pattern = (tab.text as NSString).substring(with: selection)
            }
        }
        isFindVisible = true
        isReplaceVisible = replace
        focusFindFieldToken += 1
        find.refreshHighlights()
    }

    func closeFind() {
        isFindVisible = false
        isReplaceVisible = false
        find.clearHighlights()
        if let tab = selectedTab { window?.makeFirstResponder(tab.textView) }
    }

    func focusEditor() {
        guard let tab = selectedTab else { return }
        window?.makeFirstResponder(tab.textView)
    }
}
