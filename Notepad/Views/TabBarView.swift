import AppKit
import NotepadCore
import SwiftUI
import UniformTypeIdentifiers

/// The tab strip in the title bar: tabs with close buttons and unsaved dots,
/// drag to reorder, and a + button, as in Windows 11 Notepad.
struct TabBarView: View {
    @ObservedObject var model: WindowModel
    @ObservedObject var app: AppModel
    @State private var draggingID: UUID?

    /// Room for the window buttons on the left.
    private let leadingInset: CGFloat = 78

    var body: some View {
        ZStack(alignment: .leading) {
            WindowDragArea()
            HStack(spacing: 0) {
                Color.clear.frame(width: leadingInset)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        ForEach(model.tabs) { tab in
                            TabItemView(tab: tab, isSelected: tab.id == model.selectedTab?.id, app: app) {
                                model.select(tab)
                            }
                            .onDrag {
                                draggingID = tab.id
                                return Self.dragItem(for: tab)
                            }
                            .onDrop(of: [.notepadTab], delegate: TabDropDelegate(target: tab.id, model: model, draggingID: $draggingID))
                        }
                        Button {
                            app.newTab()
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .medium))
                                .frame(width: 28, height: 28)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(ChromeButtonStyle())
                        .help("New tab (⌘N)")
                        .accessibilityLabel("New tab")
                        .accessibilityIdentifier("new-tab")
                        .padding(.leading, 4)
                    }
                    .padding(.top, 6)
                    // The strip is in the title bar, where AppKit turns a
                    // drag into a window move. Over the tabs a drag must
                    // reorder them, so the window is not movable while the
                    // pointer is there. It stays movable elsewhere, which
                    // empty title bar drags and window tiling need.
                    .onHover { inside in model.window?.isMovable = !inside }
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 40)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            loadFileURLs(from: providers) { urls in app.open(urls: urls, preferredWindow: model.window) }
            return true
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tabs")
    }

    /// A dragged tab carries a private type, so dropping it on the editor or
    /// in another app does not insert its identifier as text.
    static func dragItem(for tab: TabModel) -> NSItemProvider {
        let provider = NSItemProvider()
        let id = Data(tab.id.uuidString.utf8)
        provider.registerDataRepresentation(forTypeIdentifier: UTType.notepadTab.identifier, visibility: .ownProcess) { completion in
            completion(id, nil)
            return nil
        }
        return provider
    }

    private func loadFileURLs(from providers: [NSItemProvider], completion: @escaping ([URL]) -> Void) {
        var urls: [URL] = []
        let group = DispatchGroup()
        for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            group.enter()
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                if let url { DispatchQueue.main.async { urls.append(url) } }
                group.leave()
            }
        }
        group.notify(queue: .main) { completion(urls) }
    }
}

extension UTType {
    /// A tab being dragged in the tab bar (declared in Info.plist).
    static let notepadTab = UTType(exportedAs: "io.github.shlomi1993.notepad.tab")
}

private struct TabDropDelegate: DropDelegate {
    let target: UUID
    let model: WindowModel
    @Binding var draggingID: UUID?

    func dropEntered(info: DropInfo) {
        guard let dragging = draggingID, dragging != target,
            let from = model.tabs.firstIndex(where: { $0.id == dragging }),
            let to = model.tabs.firstIndex(where: { $0.id == target })
        else { return }
        withAnimation(.easeInOut(duration: 0.15)) {
            model.moveTab(from: from, to: to)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        draggingID = nil
        return true
    }
}

struct TabItemView: View {
    @ObservedObject var tab: TabModel
    let isSelected: Bool
    let app: AppModel
    let onSelect: () -> Void
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "doc.text")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text(tab.displayName)
                .font(.system(size: 12))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 180, alignment: .leading)
            closeOrDirty
        }
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .frame(height: 30)
        .frame(minWidth: 120, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 7, topTrailingRadius: 7)
                .fill(isSelected ? Color(nsColor: .textBackgroundColor) : (isHovering ? Color.primary.opacity(0.06) : Color.clear))
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
        .onHover { isHovering = $0 }
        .contextMenu {
            Button("Close Tab") { app.closeTab(tab) }
            Button("Close Other Tabs") { app.closeOtherTabs(than: tab) }
            Button("Close Tabs to the Right") { app.closeTabsToTheRight(of: tab) }
            if let url = tab.fileURL {
                Divider()
                Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                Button("Copy Path") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(url.path, forType: .string)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tab.isDirty ? "\(tab.displayName), unsaved changes" : tab.displayName)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction { onSelect() }
        .accessibilityAction(named: "Close tab") { app.closeTab(tab) }
        .accessibilityIdentifier("tab-\(tab.displayName)")
        .help(tab.fileURL?.path ?? tab.displayName)
    }

    /// Windows 11 shows a dot for unsaved tabs and swaps it for × on hover.
    @ViewBuilder private var closeOrDirty: some View {
        Button {
            app.closeTab(tab)
        } label: {
            ZStack {
                if tab.isDirty && !isHovering {
                    Circle().fill(Color.primary.opacity(0.75)).frame(width: 7, height: 7)
                } else {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .semibold))
                }
            }
            .frame(width: 18, height: 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(ChromeButtonStyle())
        .opacity(isSelected || isHovering || tab.isDirty ? 1 : 0.0)
        .accessibilityLabel("Close \(tab.displayName)")
        .accessibilityIdentifier("close-tab")
    }
}

struct ChromeButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.primary)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.15 : 0.0))
            )
            .modifier(HoverHighlight())
    }
}

private struct HoverHighlight: ViewModifier {
    @State private var hovering = false
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(hovering ? 0.08 : 0)))
            .onHover { hovering = $0 }
    }
}

/// Empty title-bar space that drags the window and zooms on double-click.
struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                let action = UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") ?? "Maximize"
                if action == "Minimize" { window?.performMiniaturize(nil) } else if action != "None" { window?.performZoom(nil) }
            } else {
                window?.performDrag(with: event)
            }
        }
    }
}
