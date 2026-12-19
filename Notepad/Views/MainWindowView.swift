import AppKit
import NotepadCore
import SwiftUI

/// The window content: tab strip (in the title bar), toolbar row, editor with
/// the find flyout, and status bar, top to bottom as in Windows 11 Notepad.
struct MainWindowView: View {
    @ObservedObject var model: WindowModel
    @ObservedObject var app: AppModel
    @ObservedObject var preferences: Preferences

    var body: some View {
        VStack(spacing: 0) {
            TabBarView(model: model, app: app)
                .frame(height: WindowController.tabBarHeight)
            if preferences.showToolbar, let tab = model.selectedTab {
                ToolbarRowView(model: model, tab: tab, app: app)
                Divider()
            }
            ZStack(alignment: .topTrailing) {
                EditorContainer(model: model)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if model.isFindVisible {
                    FindBarView(model: model, find: model.find)
                        .padding(.top, 8)
                        .padding(.trailing, 20)
                        .transition(.opacity)
                }
            }
            if preferences.showStatusBar, let tab = model.selectedTab {
                Divider()
                StatusBarView(tab: tab, status: tab.status, app: app)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(isPresented: $model.isGoToVisible) {
            if let tab = model.selectedTab {
                GoToLineView(tab: tab, isPresented: $model.isGoToVisible)
            }
        }
    }
}

/// Hosts the selected tab's scroll view. Every tab keeps its own view, so
/// switching tabs is instant and keeps undo, selection, and scroll position.
struct EditorContainer: NSViewRepresentable {
    @ObservedObject var model: WindowModel

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ container: NSView, context: Context) {
        guard let tab = model.selectedTab else {
            for view in container.subviews { view.removeFromSuperview() }
            return
        }
        let scrollView = tab.scrollView
        guard scrollView.superview !== container else { return }
        let hadFocus = container.window?.firstResponder is EditorTextView
        for view in container.subviews { view.removeFromSuperview() }
        scrollView.frame = container.bounds
        scrollView.autoresizingMask = [.width, .height]
        container.addSubview(scrollView)
        tab.applyWordWrap(Preferences.shared.wordWrap)
        if hadFocus || container.window?.firstResponder === container.window {
            DispatchQueue.main.async { container.window?.makeFirstResponder(tab.textView) }
        }
        tab.scheduleStatusUpdate()
    }
}
