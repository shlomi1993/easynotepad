# Notepad for macOS

A native macOS plain-text editor modeled on Windows 11 Notepad, built around
one feature: switching the **writing direction** with the keyboard chords
Windows users know. Press and release **Ctrl + Left Shift** for left to right,
or **Ctrl + Right Shift** for right to left.

It is written in Swift with SwiftUI around an AppKit `NSTextView` (TextKit 2),
has no third-party dependencies, runs in the App Sandbox, and never asks for a
permission.

| Light | Dark |
|---|---|
| ![Mixed English and Hebrew text, left to right, light mode](docs/screenshots/light-ltr.png) | ![Mixed English and Hebrew text, left to right, dark mode](docs/screenshots/dark-ltr.png) |
| ![The same text right to left, light mode](docs/screenshots/light-rtl.png) | ![The same text right to left, dark mode](docs/screenshots/dark-rtl.png) |

The screenshots are taken by a UI test (`scripts/screenshots.sh`).

**[Download Notepad for macOS](https://github.com/shlomi1993/notepad-for-macos/releases/latest/download/Notepad-for-macOS.dmg)**
(disk image, macOS 14 or later, Apple silicon and Intel) ·
[all releases](https://github.com/shlomi1993/notepad-for-macos/releases)

## Features

**Writing direction**

- Ctrl + Left Shift sets left to right; Ctrl + Right Shift sets right to left.
  The chord fires when you release it, and only if nothing else was pressed.
  By default either Ctrl key works and the Shift side decides, as on Windows.
  A *Same side only* setting needs Left Ctrl + Left Shift or Right Ctrl +
  Right Shift. The chords can be turned off.
- Format menu: Left to Right (⌃⌘L), Right to Left (⌃⌘R), Toggle Direction
  (⌃⌘T). You can change these shortcuts in Settings.
- The status bar shows `LTR →` or `← RTL`; click it to switch. The toolbar has
  LTR and RTL buttons.
- Direction applies to the whole document, with matching alignment. An opt-in
  mode sets each paragraph's direction from its first strong character
  (Unicode bidi rules P2 and P3).
- Mixed Hebrew, Arabic, English and numbers lay out by the Unicode
  Bidirectional Algorithm.
- Insert LRM, RLM, ALM, LRE, RLE, PDF, LRO, RLO, LRI, RLI, FSI, PDI, ZWJ and
  ZWNJ from the Format menu or the editor's context menu.
- Each tab keeps its own direction, also across relaunches, and new documents
  use a default direction you choose.
- Opt-in: switch the keyboard layout when the direction changes, or change the
  direction when you switch layouts.
- VoiceOver announces direction changes.

**Notepad features**

- Tabs in the title bar with unsaved dots, drag to reorder, a context menu, and
  `+`.
- Session restore of every tab, unsaved text included, after quitting or a
  crash.
- New, Open, Open Recent, Save, Save As, Save All, Page Setup, Print, and
  opening files from Finder, the Dock, or by dropping them on the window.
- Find and replace with match case, whole word, wrap around and regular
  expressions; Go to line; Time/Date (F5) and `.LOG` files.
- Zoom (⌘+, ⌘−, ⌘0, ⌘-scroll, pinch), word wrap, and an optional status bar
  and toolbar.
- Status bar: line and column, characters (and selection), zoom, line ending
  and encoding pickers, and direction.
- Encodings: UTF-8 with or without a BOM, UTF-16 LE and BE, ANSI,
  Windows-1255 and ISO-8859-8, with detection and Reopen with Encoding.
- Line endings: CRLF, LF and CR are detected, kept, and switchable.
- Light, dark or system appearance; a font chooser; a default font that shows
  Hebrew.
- Opens files up to 1 GB.

There are no AI or cloud features. Apple's Writing Tools are turned off in the
editor.

[docs/parity.md](docs/parity.md) compares every feature with Windows 11
Notepad.

## Keyboard shortcuts

| Action | Shortcut |
|---|---|
| Left to right | **Ctrl + Left Shift** (press and release), or ⌃⌘L |
| Right to left | **Ctrl + Right Shift** (press and release), or ⌃⌘R |
| Toggle direction | ⌃⌘T, or click the direction in the status bar |
| New tab, new window | ⌘N, ⇧⌘N |
| Open, Save, Save As, Save All | ⌘O, ⌘S, ⇧⌘S, ⌥⌘S |
| Print, Page Setup | ⌘P, ⇧⌘P |
| Close tab, close window | ⌘W, ⇧⌘W |
| Next, previous tab | ⌃⇥, ⌃⇧⇥ |
| Go to tab 1–8, last tab | ⌘1–⌘8, ⌘9 |
| Find, Replace | ⌘F, ⌥⌘F |
| Find next, previous | ⌘G, ⇧⌘G, or F3, ⇧F3 |
| Go to line | ⌘L |
| Time/Date | F5 |
| Font | ⌘T |
| Zoom in, out, restore | ⌘+, ⌘−, ⌘0 |
| Word wrap | ⌥⌘Z |
| Keyboard shortcut list | ⌘/ |

⌘ takes the place of Ctrl. Where Notepad's shortcut means something else on
macOS, the macOS meaning wins: Replace is ⌥⌘F because ⌘H hides the app, and Go
to line is ⌘L because ⌘G is Find Next.

## Building

Requirements: macOS 14 or later, Xcode 16 or later,
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
xcodegen                     # regenerate Notepad.xcodeproj from project.yml
open Notepad.xcodeproj       # or build from the command line:
xcodebuild -project Notepad.xcodeproj -scheme Notepad -destination 'platform=macOS' build
```

If `xcode-select` points to the Command Line Tools, prefix the commands with
`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

| Task | Command |
|---|---|
| All tests | `xcodebuild -project Notepad.xcodeproj -scheme Notepad -destination 'platform=macOS' test` |
| Core and app tests only (no UI tests) | add `-only-testing:NotepadCoreTests -only-testing:NotepadTests` |
| Lint | `xcrun swift-format lint --strict -r Notepad NotepadCore NotepadTests NotepadUITests` |
| Release zip and disk image in `dist/` | `scripts/release.sh` |
| Screenshots | `scripts/screenshots.sh` |
| App icon | `scripts/make-icon.sh` |
| Publish a release | Set `MARKETING_VERSION` in `project.yml`, then push a matching tag: `git tag v1.0.0 && git push origin v1.0.0` |

## Installing

[Download the disk image](https://github.com/shlomi1993/notepad-for-macos/releases/latest/download/Notepad-for-macOS.dmg),
open it, and drag **Notepad** onto **Applications**.

The release build is signed ad hoc with the hardened runtime and is not
notarized. A copy you built yourself opens normally. A downloaded copy is
blocked the first time: open it once, then choose **Open Anyway** in System
Settings → Privacy & Security.

## Project layout

| Path | What it holds |
|---|---|
| `NotepadCore/` | Framework with no UI: the chord state machine, modifier decoding, bidi analysis, encodings, line endings, search, session storage. |
| `Notepad/` | The app: SwiftUI windows, tab bar, status bar, settings, and the `NSTextView` editor. |
| `NotepadCoreTests/`, `NotepadTests/`, `NotepadUITests/` | Unit tests, tests hosted in the app, and UI tests. |
| `docs/` | [research.md](docs/research.md), [design.md](docs/design.md), [parity.md](docs/parity.md). |

## Tests

- **201 tests**: 129 core unit tests, 65 tests hosted in the app (TextKit 2
  layout, bidi, the chord monitor, editor features, performance) and 7 UI
  tests. One UI test is skipped unless the test runner has the Accessibility
  permission (see below).
- **Line coverage:** NotepadCore 98.0%, app target 60.1%.
- **Performance** on an M2 Pro (Debug app, NotepadCore optimized):

  | Target | Result |
  |---|---|
  | Typing in a 10 MB file, under 16 ms | median 1.3 ms, 95th percentile 1.9 ms |
  | Find in 50 MB, under 1 s | 529 ms plain text, 276 ms regular expression |
  | Open 100 MB without freezing | 453 ms to read and decode, 375 ms to show |
  | Switch direction in 100 MB | under 1 ms |

## Limitations

- **The chords are not verified end to end by an automated test.** Unit tests
  cover the state machine, and hosted tests send real `NSEvent` key events
  through the app. The UI test that posts the chord as hardware events needs
  the Accessibility permission for `NotepadUITests-Runner`, so it is skipped
  on a machine without that permission.
- **MacBook keyboards have no Right Control key.** With the default *Either
  Ctrl* setting, Left Ctrl + Right Shift gives right to left. *Same side only*
  needs an external keyboard.
- **The arrow keys move logically, not visually.** TextKit 2 skips caret
  positions where the direction changes. The editor moves through the text in
  order instead: Right moves forward in a left-to-right paragraph and backward
  in a right-to-left one. See [parity.md](docs/parity.md#caret-movement).
- **Hebrew in the default font.** SF Mono has no Hebrew letters, and no
  installed monospaced font has both Latin and Hebrew in one design. Hebrew is
  drawn in Courier New so columns stay aligned. Choose any font with ⌘T.
- Not built: Show Unicode control characters, dragging a tab out into a new
  window, Alt+X, and Page Setup header and footer codes.

## Name

The app is called **Notepad for macOS**. "Notepad" is an ordinary English word
for a pad of writing paper, and many unrelated editors use it. The name says
what the app is: a notepad that runs on macOS. The app does not use
"Microsoft" or "Windows Notepad" as a name, and it uses no Microsoft icons,
fonts or artwork: the toolbar uses SF Symbols, and the app icon is original
(`scripts/make-icon.swift` draws it). "Windows" appears in the app only in
technical names: the Windows-1252 and Windows-1255 encodings, and the
"Windows (CRLF)" line ending, which is what Notepad calls it. The About panel
states that the project is not affiliated with Microsoft.

## How this was built

The app, its tests and its documentation were written by Claude (Anthropic's
AI model) in Claude Code, working from the prompt below. Commits made this way
carry a `Co-Authored-By: Claude` line.

<details>
<summary>The original prompt (click to expand)</summary>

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

</details>

## License

[MIT](LICENSE)
