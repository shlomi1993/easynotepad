import AppKit
import NotepadCore

/// Prints a tab's text with its font and writing direction.
enum Printing {
    static func print(tab: TabModel, window: NSWindow) {
        let info = (NSPrintInfo.shared.copy() as? NSPrintInfo) ?? NSPrintInfo.shared
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.isVerticallyCentered = false
        info.isHorizontallyCentered = false
        info.dictionary()[NSPrintInfo.AttributeKey.headerAndFooter] = true
        let width = info.paperSize.width - info.leftMargin - info.rightMargin
        let view = PrintTextView(frame: NSRect(x: 0, y: 0, width: width, height: 100))
        view.title = tab.displayName
        view.isRichText = false
        view.textContainerInset = .zero
        let base = Preferences.shared.editorFont
        let font = NSFont(descriptor: base.fontDescriptor, size: base.pointSize) ?? base
        view.textStorage?.setAttributedString(
            NSAttributedString(
                string: tab.text,
                attributes: [.font: font, .foregroundColor: NSColor.black]))
        if let storage = view.textStorage {
            DirectionStyler.applyAll(to: storage, document: tab.direction, mode: Preferences.shared.directionMode)
        }
        view.isVerticallyResizable = true
        view.sizeToFit()
        let operation = NSPrintOperation(view: view, printInfo: info)
        operation.jobTitle = tab.displayName
        operation.showsPrintPanel = true
        operation.showsProgressPanel = true
        operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }
}

private final class PrintTextView: NSTextView {
    var title = ""
    override var printJobTitle: String { title }
}
