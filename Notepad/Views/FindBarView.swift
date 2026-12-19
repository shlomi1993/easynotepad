import AppKit
import NotepadCore
import SwiftUI

/// The find and replace flyout at the top right of the editor.
struct FindBarView: View {
    @ObservedObject var model: WindowModel
    @ObservedObject var find: FindModel
    @FocusState private var focusedField: Field?

    enum Field { case find, replace }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Button {
                    model.isReplaceVisible.toggle()
                } label: {
                    Image(systemName: model.isReplaceVisible ? "chevron.down" : "chevron.right")
                        .frame(width: 18, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(ChromeButtonStyle())
                .help(model.isReplaceVisible ? "Hide replace" : "Show replace")
                .accessibilityLabel("Toggle replace")

                TextField("Find", text: $find.pattern)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 220)
                    .focused($focusedField, equals: .find)
                    .onSubmit { find.findNext(direction: NSEvent.modifierFlags.contains(.shift) ? .backward : .forward) }
                    .accessibilityIdentifier("find-field")

                iconButton("arrow.up", "Find previous (⇧⌘G)") { find.findNext(direction: .backward) }
                iconButton("arrow.down", "Find next (⌘G)") { find.findNext(direction: .forward) }
                optionsMenu
                iconButton("xmark", "Close (Esc)") { model.closeFind() }
            }
            if model.isReplaceVisible {
                HStack(spacing: 4) {
                    Color.clear.frame(width: 22, height: 1)
                    TextField("Replace", text: $find.replacement)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 220)
                        .focused($focusedField, equals: .replace)
                        .onSubmit { find.replace() }
                        .accessibilityIdentifier("replace-field")
                    Button("Replace") { find.replace() }
                        .accessibilityIdentifier("replace-button")
                    Button("Replace All") { find.replaceAll() }
                        .accessibilityIdentifier("replace-all-button")
                }
                .controlSize(.small)
            }
            if !find.message.isEmpty {
                Text(find.message)
                    .font(.system(size: 11))
                    .foregroundStyle(find.isError ? Color.red : Color.secondary)
                    .padding(.leading, 26)
                    .accessibilityIdentifier("find-message")
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(nsColor: .windowBackgroundColor))
                .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
        )
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25)))
        .onExitCommand { model.closeFind() }
        .onAppear { focusedField = .find }
        .onChange(of: model.focusFindFieldToken) { focusedField = .find }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Find and replace")
    }

    private func iconButton(_ symbol: String, _ help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(ChromeButtonStyle())
        .help(help)
        .accessibilityLabel(String(help.prefix { $0 != "(" }).trimmingCharacters(in: .whitespaces))
    }

    private var optionsMenu: some View {
        Menu {
            Toggle("Match case", isOn: $find.options.matchCase)
            Toggle("Whole word", isOn: $find.options.wholeWord)
            Toggle("Regular expression", isOn: $find.options.useRegex)
            Divider()
            Toggle("Wrap around", isOn: $find.options.wrapAround)
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: 26)
        .help("Search options")
        .accessibilityLabel("Search options")
    }
}

/// Go To Line, as Notepad's Ctrl+G dialog.
struct GoToLineView: View {
    let tab: TabModel
    @Binding var isPresented: Bool
    @State private var text = ""
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Go to line").font(.headline)
            TextField("Line number (1–\(tab.lineCount))", text: $text)
                .textFieldStyle(.roundedBorder)
                .frame(width: 240)
                .onSubmit(go)
                .accessibilityIdentifier("goto-field")
            if let error {
                Text(error).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button("Cancel") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
                Button("Go To", action: go)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .onAppear { text = "\(tab.status.caret.line)" }
    }

    private func go() {
        guard let line = Int(text.trimmingCharacters(in: .whitespaces)), line >= 1 else {
            error = "Enter a line number."
            return
        }
        guard line <= tab.lineCount else {
            error = "The line number is beyond the total number of lines (\(tab.lineCount))."
            return
        }
        isPresented = false
        DispatchQueue.main.async { tab.goToLine(line) }
    }
}
