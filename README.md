<p align="center">
  <img src="Notepad/Resources/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" alt="EasyNotepad icon" width="80">
</p>

<h1 align="center">EasyNotepad</h1>

<p align="center">
  <b>A native Mac text editor inspired by Windows 11 Notepad.</b><br>
  Tabs, session restore and Ctrl + Shift writing-direction switching, in Swift, SwiftUI and AppKit.
</p>

<p align="center">
  <a href="https://github.com/shlomi1993/notepad-for-macos/releases/latest/download/EasyNotepad.dmg">
    <img src="https://img.shields.io/badge/Download_for_macOS-EasyNotepad.dmg-0A84FF?style=for-the-badge" alt="Download EasyNotepad.dmg" height="48">
  </a>
</p>

<p align="center">
  <a href="https://github.com/shlomi1993/notepad-for-macos/releases/latest"><img src="https://img.shields.io/github/v/release/shlomi1993/notepad-for-macos?style=flat-square&label=latest&color=0A84FF" alt="Latest release"></a>
  <a href="https://github.com/shlomi1993/notepad-for-macos/releases"><img src="https://img.shields.io/github/downloads/shlomi1993/notepad-for-macos/total?style=flat-square&label=downloads&color=0A84FF" alt="Total downloads"></a>
  <a href="https://github.com/shlomi1993/notepad-for-macos/actions/workflows/ci.yml"><img src="https://github.com/shlomi1993/notepad-for-macos/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
  <a href="#development"><img src="https://img.shields.io/badge/Swift-5-F05138?style=flat-square" alt="Swift 5"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/shlomi1993/notepad-for-macos?style=flat-square&color=555" alt="MIT license"></a>
  <a href="docs/prompt.md"><img src="https://img.shields.io/badge/built_with-Claude_Code-D97757?style=flat-square" alt="Built with Claude Code"></a>
</p>

<table>
  <tr>
    <td width="50%" align="center"><img src="docs/screenshots/light-ltr.png" alt="Mixed English and Hebrew text, left to right, light mode"><br><sub>☀️ Light · LTR</sub></td>
    <td width="50%" align="center"><img src="docs/screenshots/dark-ltr.png" alt="Mixed English and Hebrew text, left to right, dark mode"><br><sub>🌙 Dark · LTR</sub></td>
  </tr>
  <tr>
    <td width="50%" align="center"><img src="docs/screenshots/light-rtl.png" alt="The same text right to left, light mode"><br><sub>☀️ Light · RTL</sub></td>
    <td width="50%" align="center"><img src="docs/screenshots/dark-rtl.png" alt="The same text right to left, dark mode"><br><sub>🌙 Dark · RTL</sub></td>
  </tr>
</table>

<p align="center"><sub>The screenshots are taken by a UI test.</sub></p>

## Switch direction the Windows way

Press and release:

| Keys | Direction |
|---|---|
| **Ctrl + Left Shift** | Left to right |
| **Ctrl + Right Shift** | Right to left |

Mac keyboards have **Right Option** where PC keyboards have Right Ctrl, so
**Right Option + Right Shift** sets right to left too: your right hand works as
it does on Windows.

You can also use the Format menu (⌃⌘L, ⌃⌘R, ⌃⌘T), the toolbar buttons, or the
`LTR →` / `← RTL` toggle in the status bar. The app never asks for a permission,
and the chords can be turned off in Settings.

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

1. [Download the disk image](https://github.com/shlomi1993/notepad-for-macos/releases/latest/download/EasyNotepad.dmg).
   It needs macOS 14 or later, on Apple silicon or Intel.
2. Open it and drag **EasyNotepad** onto **Applications**.
3. The first time you open the app, macOS blocks it, because the app is not
   notarized by Apple. Go to System Settings → Privacy & Security and choose
   **Open Anyway**.

**Had it when it was called Notepad for macOS?** Quit the app, install
EasyNotepad, then delete the old **Notepad** from Applications. Your tabs and
settings are kept.

## Troubleshooting

<details>
<summary>“Notepad cannot be opened because of a problem”</summary>

<br>

The first 1.0.0 download, available for a few hours on December 20, 2026,
had a signing bug that made it quit as soon as it started.
[Download EasyNotepad](https://github.com/shlomi1993/notepad-for-macos/releases/latest/download/EasyNotepad.dmg)
and delete the old **Notepad** from Applications. Your tabs and settings are
kept.

If the new download also shows this message, please
[open an issue](https://github.com/shlomi1993/notepad-for-macos/issues) and
attach the newest `EasyNotepad-….ips` file from `~/Library/Logs/DiagnosticReports`.

</details>

<details>
<summary>“EasyNotepad Not Opened” or “Apple could not verify EasyNotepad”</summary>

<br>

This is expected the first time, because the app is not notarized by Apple.

1. Click **Done** (not **Move to Trash**).
2. Open System Settings → Privacy & Security.
3. Scroll down to the message about EasyNotepad and click **Open Anyway**.

You only need to do this once.

</details>

<details>
<summary>“EasyNotepad is damaged and can't be opened”</summary>

<br>

macOS can say this about a downloaded app that isn't notarized. Move the app
to **Applications**, then run this in Terminal:

```sh
xattr -dr com.apple.quarantine /Applications/EasyNotepad.app
```

</details>

<details>
<summary>The Ctrl + Shift chords do nothing</summary>

<br>

- Press both keys and **release** them, with no other key in between. The
  direction changes when you let go.
- Check that **Enable Ctrl+Shift direction chords** is on in Settings →
  Writing Direction.
- Mac keyboards have no Right Control key. Use **Right Option + Right Shift**
  (the same hand position as Right Ctrl + Right Shift on a PC keyboard), or
  Left Ctrl + Right Shift. Check that **Right Option works as Right Control**
  is on in Settings → Writing Direction.
- Apps that remap keys, such as Karabiner-Elements, can hide the chord from
  EasyNotepad. Try with them paused.
- The menu shortcuts always work: ⌃⌘L, ⌃⌘R and ⌃⌘T.

</details>

## Known limitations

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
many unrelated editors. The app was first released as "Notepad for macOS", so
the repository and the code still use that name. The app does not use
Microsoft's icons, fonts or artwork, and its icon is original. Inside the
app, "Windows" appears only in technical names, such as the Windows-1255
encoding and the "Windows (CRLF)" line ending.

**Disclaimer.** This is an independent project. It is not affiliated with or
endorsed by Microsoft or Apple. Microsoft and Windows are trademarks of the
Microsoft group of companies. Apple, Mac and macOS are trademarks of Apple Inc.
They are used here only to describe what the app is modeled on and what it runs
on.

**How it was built.** Claude, Anthropic's AI model, wrote the app, its tests
and its documentation in Claude Code, from [the original prompt](docs/prompt.md).

**License.** [MIT](LICENSE)
