# The original prompt

Notepad for macOS was built by Claude (Anthropic's AI model) in Claude Code
from the prompt below, given in one message at the start of the project. It is
reproduced as written.

---

# Mission

Build **Notepad for macOS**, a native macOS text editor that is as close as legally and technically possible to the modern Windows 11 Notepad (tabs, session restore, status bar, dark mode, find and replace). It must add one thing that Windows has and macOS lacks: **instant, keyboard-driven switching of writing direction (LTR and RTL), exactly like Windows does it.** The author writes in Hebrew, English, and mixed text all day, so bidirectional text is a first-class feature and not an afterthought.

The repo is https://github.com/shlomi1993/notepad-for-macos. Own the whole job: research, design, implementation, testing, and documentation. Work autonomously, and ask me only if you hit a decision that is truly mine to make and can't be undone.

# The signature feature: effortless writing direction

On Windows Notepad, pressing Left Ctrl + Left Shift sets left-to-right, and pressing Right Ctrl + Right Shift sets right-to-left. They are modifier-only chords with no letter key. The same-side pairing is what makes it work. macOS has no such thing.

Requirements:

1. **Windows-style chords.** Implement the modifier-only chords: Left Control + Left Shift → LTR, Right Control + Right Shift → RTL. Research the exact Windows behavior first, including when the chord fires (on release or on press, and what happens if another key is pressed in between) and what it applies to (current paragraph, selection, or whole document). Mimic it, and document your findings.
2. **How to detect them.** Use an in-app `NSEvent` local monitor on `.flagsChanged`, and read the device-dependent modifier bits (for example `NX_DEVICELSHIFTKEYMASK`, `NX_DEVICERSHIFTKEYMASK`, `NX_DEVICELCTLKEYMASK`, `NX_DEVICERCTLKEYMASK`) to tell left from right. Do NOT use a global event tap, because that needs Accessibility or Input Monitoring permission and the app must work with zero permission prompts. Make the detection robust: ignore chords where any other modifier or key is involved, debounce, and test the state machine in isolation.
3. **Always-available alternatives**, because some keyboards and remappers break chords: a menu item pair (Format → Left to Right / Right to Left) with real shortcuts, a one-click toggle button in the status bar, and a toolbar button. Pick default shortcuts that do not collide with macOS system shortcuts, and make them rebindable in Settings. Also provide a setting to switch the chords off.
4. **Visible state.** The status bar always shows the current direction (for example "LTR" or "RTL" with an arrow icon). The caret, alignment, and text flow must change immediately and visibly when the direction changes.
5. **Mixed content must just work.** Hebrew inside English paragraphs and English inside Hebrew paragraphs, numbers, punctuation, parentheses, and URLs must render with correct Unicode bidi behavior (UAX #9), and caret movement, selection, and deletion must behave correctly across direction boundaries. Use TextKit 2 (`NSTextView`) writing-direction support properly (base writing direction and paragraph alignment together, natural alignment where appropriate), and verify with tricky test strings. Test insertion of Unicode directional marks (LRM, RLM, LRE, RLE, PDF, LRI, RLI, FSI, PDI) from a Format menu or a context menu, as Windows offers.
6. **Optional but desirable:** an opt-in setting that switches the macOS keyboard input source to match the chosen direction (Hebrew layout for RTL, English layout for LTR), and the reverse, so the layout follows the direction. This must use only public Text Input Sources APIs and be off by default. Add a second opt-in setting for "auto direction by first strong character per paragraph".
7. **Persistence.** Remember direction per document and per tab in the session restore data, and let the user choose the default direction for new documents.

# Constraints and defaults

- Platform: macOS 14+ on Apple Silicon (an M2 Pro MacBook Pro is the dev machine).
- Language and UI: Swift 5.9+, SwiftUI for the chrome (tabs, menus, status bar, dialogs), AppKit `NSTextView` (TextKit 2) for the editor. No Electron, no web views.
- Build: a reproducible Xcode project (XcodeGen or Tuist, or plain Xcode) that builds with `xcodebuild` from the command line. No third-party dependencies unless clearly justified.
- Legal: do NOT copy Microsoft's icons, fonts, or assets. Use SF Symbols or original art, and an original app icon. Imitate layout, behavior, and feel. Do not use Microsoft trademarks in the UI. Name it "Notepad for macOS" or a similar neutral name and note the rationale in the README.
- Exclude all AI features (Copilot, Rewrite, Summarize) and anything cloud-based.

# Phase 1: Research (write to `docs/research.md`)

1. Use web search to document modern Windows 11 Notepad precisely: window layout, menu bar (File, Edit, Format, View), tabs, status bar contents, keyboard shortcuts, Find and Replace behavior (including regex, wrap-around, match case, whole word), Go To line, zoom, word wrap, date and time insertion (F5), spell check and autocorrect, autosave and session restore, recent files, encoding and line-ending handling, and the dark mode and theme settings. Record source URLs.
2. Research precisely how Windows handles the Ctrl+Shift direction chords, including edge cases, and how Windows Notepad's "Right to left Reading order" works. Also research how `NSTextView` and TextKit 2 handle writing direction, bidi caret movement, and the `NSParagraphStyle.baseWritingDirection` and `NSTextView.baseWritingDirection` APIs, so you know the real constraints.
3. Decide where macOS conventions should win (Command shortcuts, native tabs or a custom tab bar, the standard open and save panels, full-screen, Services, Dictionary lookup). Rule: keep Notepad's look and behavior, but follow macOS conventions for system integration.
4. End with a feature checklist (must, should, could).

# Phase 2: Design (write to `docs/design.md`)

- Architecture and module breakdown, with a UI-free core (`NotepadCore`: document model, encoding detection and conversion, line-ending handling, find and replace engine, session store, bidi and direction state machine) and a UI layer. The direction chord detector must be a pure, testable state machine that takes modifier events and emits direction commands.
- Editor design: tabs as documents, plain text only, large-file performance (open a 100 MB file without freezing; consider the same limits Windows has and document them), and undo and redo per tab.
- Encoding: UTF-8 (with and without BOM), UTF-16 LE and BE, ANSI as the local code page, plus **Windows-1255 (Hebrew)** and ISO-8859-8, with detection on open, a status bar encoding picker, and "Reopen with encoding". Line endings: Windows (CRLF), Unix (LF), Mac (CR), preserved on save and switchable from the status bar. Hebrew files from Windows are common, so get this right.
- Milestones, each producing a running, committed app.

# Phase 3: Implementation

**Core Notepad parity**
- Multi-tab editing with drag-reorder, tab close buttons, restore of all tabs and unsaved content after quit or crash, and "unsaved changes" indicators. New, Open, Save, Save As, Save All, and Print. Recent files and Open Recent.
- Edit menu: undo and redo, cut, copy, paste, delete, select all, find, find next and previous, replace, replace all (with regex), go to line, insert date and time, and font chooser.
- View: zoom in and out and reset (Command plus, minus, 0, and Command-scroll, with the percentage in the status bar), word wrap toggle, status bar toggle.
- Status bar: Ln and Col, character count, zoom, line ending, encoding, **writing direction**.
- Appearance: light and dark mode following the system, with an override. Default font is a monospaced system font, and the user can choose any font. Pick sensible Hebrew-capable defaults and verify that Hebrew glyphs render in the default monospaced font, with a fallback if not.
- Settings window: font, theme, wrap default, default encoding, default direction, direction chord and shortcut options, and session restore.
- Native macOS integration: standard menu bar, services, drag a file onto the Dock icon or window to open, "Open With" from Finder, set as default for `.txt`, and a proper About panel. Accessibility labels, VoiceOver support (including announcing direction changes), and full keyboard navigation. Sandboxed, ad hoc signed for development, hardened runtime.
- Performance: typing latency under 16 ms on a 10 MB file, instant tab switching, and find in a 50 MB file under one second.

# Phase 4: Testing and verification (do not skip)

1. **Unit tests** for NotepadCore: the chord state machine (cover left and right sides, wrong-side pairs, extra keys, repeated presses, releasing in different orders, and interleaving with normal typing), encoding detection and round trips (UTF-8, UTF-16, Windows-1255), line-ending preservation, find and replace including regex and Unicode, and session store round trips. Aim for at least 85% coverage of the core and report it.
2. **Bidi tests** with a corpus of tricky strings: Hebrew with English words, numbers inside Hebrew, parentheses and punctuation at direction boundaries, URLs and emails in RTL text, empty lines, and lines that begin with a neutral character. Assert on the paragraph's base direction and alignment after each command, and on the caret movement and selection extension across boundaries where the API allows.
3. **UI tests** (XCUITest) for: launch, type Hebrew and English, switch direction by menu, by status bar toggle, and by keyboard shortcut, save, reopen, and check the file bytes and encoding. If XCUITest cannot synthesize left or right-specific modifier-only chords, synthesize them with `CGEvent` posting or AppleScript in a test helper, and document the limitation honestly. Do not claim the chord is verified if it was only unit tested.
4. **Manual visual verification:** build and launch the app, take screenshots in light and dark mode showing LTR, RTL, and mixed text, and compare against screenshots of real Windows 11 Notepad from your research. Write `docs/parity.md` with what matches, what differs, and why.
5. Run `xcodebuild test` from the command line until it is green, and keep the lint config clean.
6. Add GitHub Actions CI on a macOS runner.

# Process rules

- Keep a task list and work in small milestones. Commit after each one using Conventional Commits. Prefer feature branches and PRs. Never force-push.
- Add a proper `.gitignore` and commit no build products or secrets.
- When requirements are ambiguous, copy real Windows 11 Notepad behavior, record the choice in the docs, and move on.
- If something is infeasible, record it in `docs/parity.md` with the reason and an alternative. Do not silently drop it.
- Before declaring done, re-read this prompt and check each requirement against the running app, with the direction feature checked most carefully.

# Deliverables

- A working, buildable app in the repo. `README.md` with screenshots (LTR, RTL, mixed), features, build and run instructions, keyboard shortcuts including the direction chords, and known limitations. `LICENSE` (default MIT unless I say otherwise). `docs/research.md`, `docs/design.md`, `docs/parity.md`. A script that builds a release `.app` zip.
- A final summary: what was built, test results and coverage, performance numbers, parity gaps, and suggested next steps.
