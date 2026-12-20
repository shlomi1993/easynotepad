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
        view.headerTemplate = Preferences.shared.printHeader
        view.footerTemplate = Preferences.shared.printFooter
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

final class PrintTextView: NSTextView {
    var title = ""
    var headerTemplate = PageTemplate.defaultHeader
    var footerTemplate = PageTemplate.defaultFooter
    override var printJobTitle: String { title }

    override var pageHeader: NSAttributedString { line(for: headerTemplate) }
    override var pageFooter: NSAttributedString { line(for: footerTemplate) }

    /// The header or footer for the current page: left, centre and right parts
    /// placed with tab stops across the printable width.
    func line(for template: String, page: Int? = nil) -> NSAttributedString {
        let operation = NSPrintOperation.current
        let parts = PageTemplate.expand(template, fileName: title, page: page ?? operation?.currentPage ?? 1)
        guard !parts.isEmpty else { return NSAttributedString() }
        let info = operation?.printInfo ?? NSPrintInfo.shared
        let width = info.paperSize.width - info.leftMargin - info.rightMargin
        let style = NSMutableParagraphStyle()
        style.baseWritingDirection = .leftToRight
        style.tabStops = [
            NSTextTab(textAlignment: .center, location: width / 2), NSTextTab(textAlignment: .right, location: width),
        ]
        return NSAttributedString(
            string: "\(parts.left)\t\(parts.center)\t\(parts.right)",
            attributes: [.font: NSFont.systemFont(ofSize: 9), .foregroundColor: NSColor.black, .paragraphStyle: style])
    }
}

/// Header and footer fields for the Page Setup panel, as in Notepad.
final class PageSetupAccessory: NSViewController, NSPrintPanelAccessorizing {
    private let preferences: Preferences
    private let header = NSTextField()
    private let footer = NSTextField()

    init(preferences: Preferences) {
        self.preferences = preferences
        super.init(nibName: nil, bundle: nil)
        title = "Header and Footer"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func loadView() {
        header.stringValue = preferences.printHeader
        footer.stringValue = preferences.printFooter
        for field in [header, footer] {
            field.target = self
            field.action = #selector(fieldChanged(_:))
            field.widthAnchor.constraint(equalToConstant: 260).isActive = true
        }
        header.setAccessibilityLabel("Header")
        footer.setAccessibilityLabel("Footer")
        let help = NSTextField(
            wrappingLabelWithString: "&f file name, &p page, &d date, &t time, &l &c &r left, centre, right, && ampersand")
        help.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        help.textColor = .secondaryLabelColor
        help.preferredMaxLayoutWidth = 330
        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "Header:"), header],
            [NSTextField(labelWithString: "Footer:"), footer],
            [NSGridCell.emptyContentView, help],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowSpacing = 8
        let container = NSView()
        grid.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 20),
            grid.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -20),
            grid.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            grid.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12),
        ])
        view = container
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        fieldChanged(nil)
    }

    @objc private func fieldChanged(_ sender: Any?) {
        preferences.printHeader = header.stringValue
        preferences.printFooter = footer.stringValue
    }

    func localizedSummaryItems() -> [[NSPrintPanel.AccessorySummaryKey: String]] {
        [
            [.itemName: "Header", .itemDescription: preferences.printHeader],
            [.itemName: "Footer", .itemDescription: preferences.printFooter],
        ]
    }
}
