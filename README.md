<h1 align="center">Notepad for macOS</h1>

<p align="center">
  A plain-text editor for the Mac, modeled on Windows 11 Notepad,<br>
  with Windows-style switching of the writing direction.
</p>

<p align="center">
  <a href="https://github.com/shlomi1993/notepad-for-macos/releases/latest/download/Notepad-for-macOS.dmg"><img alt="Download the .dmg for macOS" src="https://img.shields.io/badge/Download-.dmg_for_macOS-0A84FF?style=for-the-badge&labelColor=1C1C1E&logo=data:image/svg%2bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyNCAyNCI+PHBhdGggZmlsbD0id2hpdGUiIGQ9Ik0xMSAzaDJ2MTAuMTdsMy41OS0zLjU4TDE4IDExbC02IDYtNi02IDEuNDEtMS40MUwxMSAxMy4xN1Yzek01IDE5aDE0djJINXoiLz48L3N2Zz4=" height="40"></a>
</p>
<p align="center">
  <a href="https://github.com/shlomi1993/notepad-for-macos/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/shlomi1993/notepad-for-macos?style=flat-square&label=release&color=0A84FF"></a>
  <a href="https://github.com/shlomi1993/notepad-for-macos/releases"><img alt="Downloads" src="https://img.shields.io/github/downloads/shlomi1993/notepad-for-macos/total?style=flat-square&color=0A84FF"></a>
  <img alt="macOS 14 or later" src="https://img.shields.io/badge/macOS-14%2B-555?style=flat-square">
  <img alt="Apple silicon and Intel" src="https://img.shields.io/badge/Apple_silicon_%2B_Intel-universal-555?style=flat-square">
  <a href="https://github.com/shlomi1993/notepad-for-macos/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/shlomi1993/notepad-for-macos/actions/workflows/ci.yml/badge.svg"></a>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/dark-ltr.png">
    <img alt="Notepad for macOS with mixed English and Hebrew text" src="docs/screenshots/light-ltr.png" width="760">
  </picture>
</p>

## Switch direction the Windows way

Press and release:

| Keys | Direction |
|---|---|
| **Ctrl + Left Shift** | Left to right |
| **Ctrl + Right Shift** | Right to left |

You can also use the Format menu (⌃⌘L, ⌃⌘R, ⌃⌘T), the toolbar buttons, or the
`LTR →` / `← RTL` toggle in the status bar. The app never asks for a permission,
and the chords can be turned off in Settings.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/dark-rtl.png">
    <img alt="The same text with the direction set to right to left" src="docs/screenshots/light-rtl.png" width="760">
  </picture>
</p>

## Highlights

- **Right-to-left text that works.** Hebrew, Arabic, English and numbers mix
  correctly. Each tab keeps its own direction.
- **Notepad's features.** Tabs, session restore with unsaved text, find and
  replace with regular expressions, Go to line, Time/Date, and `.LOG` files.
- **Encodings and line endings.** UTF-8, UTF-16, ANSI, Windows-1255 and
  ISO-8859-8, with detection. CRLF, LF and CR are kept as they are.
- **Native and light.** Written in Swift, with no third-party code. It opens
  files up to 1 GB.
- **Private.** No AI features, no cloud, no account.

<details>
<summary><b>All features</b></summary>

<br>

**Writing direction**

- The chord fires when you release it, and only if nothing else was pressed.
  By default either Ctrl key works and the Shift side decides, as on Windows.
  The *Same side only* setting needs Left Ctrl + Left Shift or Right Ctrl +
  Right Shift.
- The menu shortcuts can be changed in Settings.
- The whole document takes one direction, with matching alignment. An opt-in
  mode sets each paragraph's direction from its first strong letter.
- Insert direction marks (LRM, RLM, ALM, LRE, RLE, PDF, LRO, RLO, LRI, RLI,
  FSI, PDI, ZWJ, ZWNJ) from the Format menu or the context menu, and show where
  they are with View → Show Unicode Control Characters.
- New documents use a default direction you choose.
- Opt-in: switch the keyboard layout with the direction, or the direction with
  the keyboard layout.
- VoiceOver announces direction changes.

**Editing and files**

- Tabs in the title bar, with unsaved dots, drag to reorder and a context menu.
- Every tab comes back after quitting or a crash, unsaved text included.
- Open, Open Recent, Save, Save As, Save All, and opening files from Finder,
  the Dock or by dropping them on the window.
- Print, and Page Setup with a header and footer using Notepad's codes (`&f`
  file name, `&p` page, `&d` date, `&t` time).
- Find and replace with match case, whole word, wrap around and regular
  expressions.
- ⌃⌥X turns a hex code into its character (`5D0` → `א`) and back.
- Reopen with a different encoding, and change the line ending from the status
  bar.

**View**

- Zoom, word wrap, and an optional status bar and toolbar.
- The status bar shows line and column, character count, zoom, line ending,
  encoding and direction.
- Light, dark or system appearance, and a font chooser.

[docs/parity.md](docs/parity.md) compares every feature with Windows 11
Notepad.

</details>

<details>
<summary><b>Keyboard shortcuts</b></summary>

<br>

| Action | Shortcut |
|---|---|
| Left to right | **Ctrl + Left Shift**, or ⌃⌘L |
| Right to left | **Ctrl + Right Shift**, or ⌃⌘R |
| Toggle direction | ⌃⌘T |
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
| Hex code ↔ character | ⌃⌥X |
| Font | ⌘T |
| Zoom in, out, restore | ⌘+, ⌘−, ⌘0 |
| Word wrap | ⌥⌘Z |
| Shortcut list | ⌘/ |

⌘ takes the place of Ctrl. Where Notepad's shortcut means something else on a
Mac, the Mac meaning wins: Replace is ⌥⌘F because ⌘H hides the app.

</details>

## Install

1. [Download the disk image](https://github.com/shlomi1993/notepad-for-macos/releases/latest/download/Notepad-for-macOS.dmg).
   It needs macOS 14 or later, on Apple silicon or Intel.
2. Open it and drag **Notepad** onto **Applications**.
3. The first time you open the app, macOS blocks it, because the app is not
   notarized by Apple. Go to System Settings → Privacy & Security and choose
   **Open Anyway**.

## Troubleshooting

<details>
<summary><b>“Notepad cannot be opened because of a problem”</b></summary>

<br>

Version 1.0.0 had a signing bug that made it quit as soon as it started.
[Download the latest version](https://github.com/shlomi1993/notepad-for-macos/releases/latest/download/Notepad-for-macOS.dmg)
and drag it onto **Applications**, replacing the old copy. Your tabs and
settings are kept.

If a newer version shows this message, please
[open an issue](https://github.com/shlomi1993/notepad-for-macos/issues) and
attach the newest `Notepad-….ips` file from `~/Library/Logs/DiagnosticReports`.

</details>

<details>
<summary><b>“Notepad Not Opened” or “Apple could not verify Notepad”</b></summary>

<br>

This is expected the first time, because the app is not notarized by Apple.

1. Click **Done** (not **Move to Trash**).
2. Open System Settings → Privacy & Security.
3. Scroll down to the message about Notepad and click **Open Anyway**.

You only need to do this once.

</details>

<details>
<summary><b>“Notepad is damaged and can't be opened”</b></summary>

<br>

macOS can say this about a downloaded app that isn't notarized. Move the app
to **Applications**, then run this in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/Notepad.app
```

</details>

<details>
<summary><b>The Ctrl + Shift chords do nothing</b></summary>

<br>

- Press both keys and **release** them, with no other key in between. The
  direction changes when you let go.
- Check that **Enable Ctrl+Shift direction chords** is on in Settings →
  Writing Direction.
- MacBook keyboards have no Right Control key: use Left Ctrl + Right Shift for
  right to left, and keep **Chord keys** set to **Either Ctrl + Left/Right Shift**.
- Apps that remap keys, such as Karabiner-Elements, can hide the chord from
  Notepad. Try with them paused.
- The menu shortcuts always work: ⌃⌘L, ⌃⌘R and ⌃⌘T.

</details>

## Known limitations

- **MacBook keyboards have no Right Control key.** Left Ctrl + Right Shift
  still sets right to left, unless you choose *Same side only*.
- **The arrow keys follow the text order**, not the screen, where directions
  mix. See [parity.md](docs/parity.md#caret-movement).
- **The default font draws Hebrew in Courier New**, because SF Mono has no
  Hebrew letters. Choose any font with ⌘T.
- You can't drag a tab out into its own window.

## Development

```sh
brew install xcodegen
xcodegen && open Notepad.xcodeproj
```

[docs/development.md](docs/development.md) covers tests, scripts, releases and
the project layout.

## About

**The name.** "Notepad" is an ordinary word for a pad of writing paper, used by
many unrelated editors, and "for macOS" says where it runs. The app does not
use Microsoft's names, icons, fonts or artwork. Its icon is original, and the
About panel states that the project is not affiliated with Microsoft. "Windows"
appears only in technical names, such as the Windows-1255 encoding and the
"Windows (CRLF)" line ending.

**How it was built.** Claude, Anthropic's AI model, wrote the app, its tests
and its documentation in Claude Code, from [the original prompt](docs/prompt.md).

**License.** [MIT](LICENSE)
