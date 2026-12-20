# Notepad for macOS

A native macOS plain-text editor modeled on Windows 11 Notepad, built around
one feature: switching the **writing direction** with the keyboard chords
Windows users know. Press and release **Ctrl + Left Shift** for left to right,
or **Ctrl + Right Shift** for right to left.

It is written in Swift with SwiftUI around an AppKit `NSTextView` (TextKit 2),
has no third-party dependencies, runs in the App Sandbox, and never asks for a
permission.

<p align="center">
  <a href="https://github.com/shlomi1993/notepad-for-macos/releases/latest/download/Notepad-for-macOS.dmg"><img alt="Download the .dmg for macOS" src="https://img.shields.io/badge/Download-.dmg_for_macOS-0A84FF?style=for-the-badge&labelColor=1C1C1E&logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI+PHBhdGggZmlsbD0id2hpdGUiIGQ9Ik0xMSAzaDJ2MTAuMTdsMy41OS0zLjU4TDE4IDExbC02IDYtNi02IDEuNDEtMS40MUwxMSAxMy4xN1Yzek01IDE5aDE0djJINXoiLz48L3N2Zz4=" height="40"></a>
</p>
<p align="center">
  <a href="https://github.com/shlomi1993/notepad-for-macos/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/shlomi1993/notepad-for-macos?style=flat-square&label=release&color=0A84FF"></a>
  <a href="https://github.com/shlomi1993/notepad-for-macos/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/shlomi1993/notepad-for-macos/total?style=flat-square&color=0A84FF"></a>
  <img alt="macOS 14 or later" src="https://img.shields.io/badge/macOS-14%2B-555?style=flat-square">
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/Apple_silicon_%2B_Intel-universal-555?style=flat-square">
  <a href="https://github.com/shlomi1993/notepad-for-macos/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/shlomi1993/notepad-for-macos/actions/workflows/ci.yml/badge.svg"></a>
</p>

| Light | Dark |
|---|---|
| ![Mixed English and Hebrew text, left to right, light mode](docs/screenshots/light-ltr.png) | ![Mixed English and Hebrew text, left to right, dark mode](docs/screenshots/dark-ltr.png) |
| ![The same text right to left, light mode](docs/screenshots/light-rtl.png) | ![The same text right to left, dark mode](docs/screenshots/dark-rtl.png) |

The screenshots are taken by a UI test (`scripts/screenshots.sh`).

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
  ZWNJ from the Format menu or the editor's context menu, and show where
  they are (View → Show Unicode Control Characters).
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
- New, Open, Open Recent, Save, Save As, Save All, Print, and opening files
  from Finder, the Dock, or by dropping them on the window.
- Page Setup with a header and footer, using the same codes as Notepad
  (`&f` file name, `&p` page, `&d` date, `&t` time, `&l` `&c` `&r` alignment).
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
| Hex code ↔ character (`5D0` ↔ `א`) | ⌃⌥X |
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
| `docs/` | [research.md](docs/research.md), [design.md](docs/design.md), [parity.md](docs/parity.md), and [prompt.md](docs/prompt.md), the prompt the project was built from. |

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
- Not built: dragging a tab out into a new window.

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
AI model) in Claude Code, working from [the original prompt](docs/prompt.md).
Commits made this way carry a `Co-Authored-By: Claude` line.

## License

[MIT](LICENSE)
