# Research: Windows 11 Notepad, its direction chords, and TextKit 2

This document records what I found about the modern Windows 11 Notepad and the
platform facts that constrain a faithful macOS port. Every fact carries a
source. Facts I could not confirm from a source I read are marked
**[unverified]**. They come from general knowledge of Windows and should be
checked on a real Windows 11 machine.

Research date: December 2026. The current Windows 11 Notepad release is
11.2609.11 (12 November 2026) [S4].

## Sources

| Id | Source |
|----|--------|
| S1 | Microsoft Learn, *EN_ALIGN_RTL_EC notification code*: <https://learn.microsoft.com/en-us/windows/win32/controls/en-align-rtl-ec> (and the twin *EN_ALIGN_LTR_EC* page) |
| S2 | Microsoft Learn, *Edit Control Text Operations*: <https://learn.microsoft.com/en-us/windows/win32/controls/edit-controls-text-operations> |
| S3 | Murray Sargent (Microsoft), *RichEdit Hot Keys*, 17 Jan 2021: <https://devblogs.microsoft.com/math-in-office/richedit-hot-keys/> |
| S4 | Wikipedia, *Windows Notepad*: <https://en.wikipedia.org/wiki/Windows_Notepad> |
| S5 | Murray Sargent (Microsoft), *Windows 11 Notepad*, 22 Feb 2022: <https://devblogs.microsoft.com/math-in-office/windows-11-notepad/> |
| S6 | Microsoft Q&A, *Disable Right Ctrl+Shift switching Notepad from LTR to RTL, Windows 11* (2024): <https://learn.microsoft.com/en-us/answers/questions/4065850/disable-right-ctrl-shift-switching-notepad-from-le> |
| S7 | Keyman blog, *Editing right-to-left text with Keyman Desktop*, Sep 2011: <https://blog.keyman.com/2011/09/editing-right-to-left-text-with-keyman-desktop-hints-and-tricks/> |
| S8 | PCGlance, *Notepad Text Right to Left? Press Ctrl and Left Shift* (updated Oct 2026): <https://pcglance.com/notepad-text-right-to-left/> |
| S9 | MS Office Forums, *Shortcut problem: right to left text direction* (seen through search excerpt only, page returned 403): <https://www.msofficeforums.com/word/21179-shortcut-problem-right-left-text-direction.html> |
| S10 | MarkText PR #5626, *switch text direction with Ctrl+Shift* (Oct 2026, closed): <https://github.com/marktext/marktext/pull/5626> |
| S11 | LibreOffice bug 169787, *Ctrl + Shift cancels the right alignment* (Dec 2025): <https://mail-archive.com/libreoffice-bugs@lists.freedesktop.org/msg1126815.html> |
| S12 | Thurrott, *Windows 11 Field Guide: Notepad (25H2)*, Apr 2026: <https://www.thurrott.com/books/windows-11-field-guide/productivity-apps/334641/notepad-25h2> |
| S13 | Make Tech Easier, *Using Tabs in Windows Notepad*, Jan 2025: <https://maketecheasier.com/windows-notepad-tabs-guide> |
| S14 | Windows Insider Blog, *Tabs in Notepad begins rolling out*, 19 Jan 2023: <https://blogs.windows.com/windows-insider/2023/01/19/tabs-in-notepad-begins-rolling-out-to-windows-insiders/> |
| S15 | gHacks, *Windows 11's Notepad is getting a character count on the status bar*, Dec 2023: <https://www.ghacks.net/2023/12/08/windows-11s-notepad-is-getting-a-character-count-on-the-status-bar/> |
| S16 | Windows Insider Blog, *Redesigned Notepad for Windows 11 begins rolling out*, 7 Dec 2021: <https://blogs.windows.com/windows-insider/2021/12/07/redesigned-notepad-for-windows-11-begins-rolling-out-to-windows-insiders/> |
| S17 | TechDows, *How to find and replace text in Notepad on Windows 11*: <https://techdows.com/how-to-find-and-replace-text-in-notepad-on-windows-11.html> |
| S18 | Ten Forums, *Find and Replace Text in Notepad in Windows 10*: <https://www.tenforums.com/tutorials/114308-find-replace-text-notepad-windows-10-a.html> |
| S19 | Eleven Forum, *Turn On or Off Automatically Save Session State for Notepad*: <https://www.elevenforum.com/t/turn-on-or-off-automatically-save-session-state-for-notepad-in-windows-11.17595/> |
| S20 | Microsoft Q&A, *Windows 11 Notepad Session Data Location*: <https://learn.microsoft.com/en-us/answers/questions/3873612/windows-11-notepad-session-data-location> |
| S21 | Tom's Hardware, *Microsoft quietly adds spellchecking and autocorrect to Notepad* (2024): <https://tomshardware.com/software/after-41-years-microsoft-quietly-adds-spellchecking-and-autocorrect-to-windows-notepad> |
| S22 | TechSpot, *Notepad gets bold, italics, and Markdown support* (2025): <https://www.techspot.com/news/108132-notepad-gets-bold-italics-markdown-support-latest-update.html> |
| S23 | Apple, `IOKit/hidsystem/IOLLEvent.h` in the macOS 15 SDK (device-dependent modifier masks) |
| S24 | Apple Developer, *NSWritingDirection* and *NSParagraphStyle.baseWritingDirection* documentation: <https://developer.apple.com/documentation/appkit/nsparagraphstyle/1535093-basewritingdirection> |
| S25 | Apple WWDC21 session 10061, *Meet TextKit 2*: <https://developer.apple.com/videos/play/wwdc2021/10061/> |
| S26 | Unicode Standard Annex #9, *Unicode Bidirectional Algorithm*: <https://www.unicode.org/reports/tr9/> |

## 1. Windows 11 Notepad: what the app is today

### 1.1 Engine and history

- The Windows 11 Notepad is a Store app built on RichEdit. It is the Office
  build of RichEdit, not the `msftedit.dll` that ships with Windows. It renders
  through DirectWrite [S5].
- The redesign shipped to Insiders on 7 Dec 2021. It brought dark mode, a new
  find and replace flyout, and multi-level undo [S16, S4].
- Tabs arrived on 19 Jan 2023 [S14]. Session restore and autosave of tabs
  followed in late 2023 [S19]. A character count in the status bar came with
  version 11.2311.29.0 [S15]. Spell check and autocorrect arrived in 2024,
  enabled by default [S21]. Markdown-style formatting (bold, italic, lists,
  links) arrived in 2025 [S22, S12]. The AI tools (Rewrite, Summarize, Write)
  are out of scope for this project.

### 1.2 Window layout

From the top down [S12, S13, S16]:

1. **Title bar with tab strip.** Tabs sit in the title bar, browser style, with
   a `+` button after the last tab. A tab shows the file name. An unsaved tab
   shows a dot in place of its close button **[unverified]**. Right-clicking a
   tab offers *Close tab*, *Close other tabs*, and *Close tabs to the right*
   [S13]. Tabs can be dragged to reorder them, or dragged out into a new
   window **[unverified]**.
2. **Menu row.** It holds *File*, *Edit*, and *View*, with the Markdown
   formatting toolbar in the centre when enabled, and the Settings gear at the
   far right [S12, S13].
3. **Editor.** A plain-text editor with no line numbers.
4. **Status bar.** It shows `Ln 1, Col 1`, then the character count, zoom
   (`100%`), line ending (`Windows (CRLF)`, `Unix (LF)`, or `Macintosh (CR)`),
   and encoding (`UTF-8`) [S15, S4]. With a selection, the count reads
   `12 of 345 characters` [S15]. The status bar can be hidden from
   *View → Status bar*.

### 1.3 Menus and keyboard shortcuts

Confirmed by sources: New tab **Ctrl+N** (some guides also list **Ctrl+T**),
New window **Ctrl+Shift+N**, Close tab **Ctrl+W**, switch tabs **Ctrl+Tab** and
**Ctrl+Shift+Tab** [S13], Find **Ctrl+F**, Replace **Ctrl+H** [S17], and zoom
**Ctrl+Plus** and **Ctrl+Minus**.

Long-standing Notepad shortcuts that I expect still hold but did not confirm
against the 2026 build **[unverified]**: Open **Ctrl+O**, Save **Ctrl+S**, Save
as **Ctrl+Shift+S**, Save all **Ctrl+Alt+S**, Print **Ctrl+P**, Close window
**Ctrl+Shift+W**, Find next **F3**, Find previous **Shift+F3**, Go to **Ctrl+G**,
Time/Date **F5**, Restore zoom **Ctrl+0**, Ctrl+mouse wheel for zoom, Select
all **Ctrl+A**, and Undo/Redo **Ctrl+Z**/**Ctrl+Y**.

The menus as I expect them on the current build **[unverified]**:

- **File:** New tab, New window, Open, Recent, Save, Save as, Save all, Page
  setup, Print, Close tab, Close window, Exit.
- **Edit:** Undo, Cut, Copy, Paste, Delete, Search with Bing (out of scope),
  Find, Find next, Find previous, Replace, Go to, Select all, Time/Date, Font.
- **View:** Zoom (in, out, restore), Status bar, Word wrap.

The context menu of the editor has *Right-to-left reading order*, *Show Unicode
control characters*, and *Insert Unicode control character* [S6, S5].

### 1.4 Find and replace

- Find (Ctrl+F) opens an inline flyout at the top of the editor that highlights
  each match. Replace (Ctrl+H) expands it with a replace field, *Replace*, and
  *Replace all* [S17].
- Options are **Match case** and **Wrap around**. With wrap off, Notepad says the
  beginning or end of the document was reached and stops [S17, S18].
- No source documents **regular expressions** or **whole word** in Windows
  Notepad. Notepad++ and Visual Studio offer them, but Windows Notepad does not
  appear to [S18]. The brief asks for both, so this app adds them and records the
  difference in `parity.md`.
- The search term and checkbox states are remembered [S18].
- Opening the flyout seeds it with the current selection **[unverified]**.

### 1.5 Go to, zoom, word wrap, date and time

- **Go to (Ctrl+G)** asks for a line number. In classic Notepad it was only
  available with word wrap off [S4]. **[unverified]** whether the modern build
  still has this limit. This app does not impose it.
- **Zoom** goes from 10% to 500% in 10% steps, and the status bar shows the
  percentage **[unverified]** for the exact range.
- **Word wrap** is a View toggle in Windows 11. It sat under Format in classic
  Notepad [S4].
- **F5** inserts the time and date in the short local format, time first, for
  example `5:42 PM 12/19/2026` **[unverified]** for the exact pattern. A document
  whose first line is `.LOG` gets a time stamp appended each time it is opened
  [S4].

### 1.6 Spell check, autocorrect, Markdown

Spell check and autocorrect have been on by default since 2024, with toggles in
Settings and a per-file-type list (.txt, .md, .srt, .ass, .lrc, .lic) [S21].
Formatting (Markdown) is on by default since 25H2 but can be turned off [S12,
S22]. The brief asks for plain text, so this app has no Markdown formatting.

### 1.7 Session restore and autosave

- Notepad saves its session automatically. You can close it without prompts and
  continue later. The saved state is not your file, so you still decide whether
  to save or discard changes when you close a tab [S19].
- Settings → *When Notepad starts*: **Continue previous session** (the default)
  or **Start new session and discard unsaved changes** [S13, S19].
- Settings → *Opening files*: **Open in a new tab** or **Open in a new window**
  [S13].
- State lives in `TabState` and `WindowState` folders under the app's
  `LocalState` [S20], which suggests a per-tab file plus a per-window file. This
  app copies that layout.

### 1.8 Encodings, line endings, limits

- Encodings: ANSI (the system code page), UTF-16 LE and BE, and UTF-8 with or
  without BOM. UTF-8 without BOM has been the default since Windows 10 1903
  [S4].
- Line endings: CRLF, LF, and CR are detected and kept [S4]. Murray Sargent
  writes that the first line ending in the file sets the default for saving
  [S5]. Notepad therefore *normalises* a mixed file to its first line ending on
  save, and this app does the same.
- Maximum file size: about 1 GB on Windows 11. Larger files trigger a dialog
  that suggests another editor [S4]. RichEdit's large-file performance "needs
  more improvement" [S5].

### 1.9 Appearance and settings

- App theme: *Light*, *Dark*, or *Use system setting* (the default) [S13, S12].
- Font: family, style, and size are set in Settings and apply to the whole
  editor [S12]. Consolas has been the default since Windows 8 [S4].
- Settings also has word wrap, spell check, autocorrect, recent files, and the
  startup options [S12, S13].

## 2. Writing direction on Windows

### 2.1 The Ctrl+Shift chords: what the sources say

1. **Mapping.** "If there is a bidirectional language installed on your system,
   for example, Arabic or Hebrew, you can change the edit control direction
   using CTRL+LSHIFT (for left to right) and CTRL+RSHIFT (for right to left)"
   [S1]. RichEdit: "handle the Ctrl+RightShift hot key to switch the BiDi
   paragraph directionality to RTL … Ctrl+LeftShift switches to LTR" [S3].
2. **Which side matters.** The side of the **Shift** key selects the direction.
   RichEdit tells the Shift keys apart by scan code (0x36 is Right Shift) [S3].
   Microsoft's docs never mention Right Control. PCGlance reports that "Either
   Ctrl key works" in Windows 11 Notepad [S8].
   *The brief's description (Right Ctrl + Right Shift → RTL) is the same-side
   case of the real rule. Windows also accepts Left Ctrl + Right Shift.* This
   matters on a Mac because **the built-in MacBook keyboard has no Right Control
   key**. A strict same-side rule would make the RTL chord impossible on the
   developer's own machine. See the decision in §2.3.
3. **Prerequisite.** The Win32 edit control requires a bidi language to be
   installed [S1]. Windows 11 Notepad honours the chord even with only US
   English installed [S8]. The macOS app therefore has no prerequisite.
4. **Scope.** In Notepad the setting "applies to the whole document". WordPad
   applies it per paragraph [S7]. The edit control docs speak of "the edit
   control direction" [S1]. Notepad exposes it as a single checkbox,
   *Right-to-left reading order*, in the context menu [S6]. **Conclusion:
   document-wide in Notepad, per-paragraph in RichEdit hosts such as WordPad and
   Word.**
5. **Alignment.** RTL reading order also right-aligns the text, and LTR
   left-aligns it [S8, S6]. The two always change together.
6. **Timing (press or release).** No Microsoft document states it. In Word,
   "Both functions are only invoked … if you press & release those keys in quick
   succession. If you hold them down so you can use the right-arrow key to
   extend the selection, the language format doesn't change" [S9]. MarkText's
   reimplementation "Fires on key release, and only when no other key was
   pressed during the chord", so Ctrl+Shift+Z still works [S10].
   **Conclusion: fire on release, cancel if any other key is pressed during
   the chord, and require a quick press.**
7. **Known annoyance.** Windows 11 Notepad users report accidental switches to
   RTL while selecting words with Ctrl+Right Shift+arrow, and ask to disable the
   chord. PowerToys cannot remap a modifier-only chord [S6, S8]. LibreOffice
   26.2 disabled the chord by default for the same reason [S11]. **Conclusion:
   the chord needs an off switch, and arrow keys must cancel it.**
8. **Notifications.** The edit control sends `EN_ALIGN_LTR_EC` and
   `EN_ALIGN_RTL_EC` to the parent "when the user has changed the edit control
   direction" [S1]. The macOS equivalent is posting a VoiceOver announcement and
   updating the status bar.
9. **Wine and ReactOS** implement neither the chord nor the notifications. Wine's
   `user32/edit.c` lists both as TODO. There is no open reference code to copy.

### 2.2 Other Windows bidi features

- **Insert Unicode control character** in the context menu: LRM, RLM, ZWJ,
  ZWNJ, LRE, RLE, LRO, RLO, PDF, and the deprecated shaping controls (NADS,
  NODS, ASS, ISS, AAFS, IAFS, RS, US) **[unverified]** for the exact list. The
  isolate controls (LRI, RLI, FSI, PDI, Unicode 6.3) are not in the classic list.
- **Show Unicode control characters** renders invisible bidi controls (for
  example RLO U+202E and LRO U+202D) as visible glyphs [S5].
- **Alt+X** converts the hex code before the caret to a character [S3].

### 2.3 Decisions for this app

| Topic | Windows | Decision |
|-------|---------|----------|
| Keys | Ctrl (either side) + Shift side | Two modes in Settings. **Windows-compatible** (the default): Shift side decides and either Control works. **Same side only**: Left Ctrl+Left Shift and Right Ctrl+Right Shift, as the brief describes. Wrong-side pairs are ignored in strict mode. |
| Timing | Release, quick, no other key | Fire when the chord is released. Any other key, modifier, mouse click, or focus loss cancels it. Holding longer than 1.5 s cancels it. Repeated fires within 120 ms are debounced. |
| Scope | Whole document | Whole document by default. The opt-in *Auto direction per paragraph* mode resolves each paragraph by its first strong character (UAX #9 rules P2 and P3) and falls back to the document direction. |
| Alignment | Follows direction | Natural alignment combined with an explicit base writing direction, so RTL is right-aligned and LTR is left-aligned. |
| Off switch | None | *Enable Ctrl+Shift direction chords* setting. |

## 3. macOS platform facts

### 3.1 Detecting left and right modifiers without permissions

- An `NSEvent.addLocalMonitorForEvents(matching: .flagsChanged)` monitor sees
  the app's own events and needs **no** Accessibility or Input Monitoring
  permission. A global monitor or a `CGEventTap` would need them.
- `NSEvent.modifierFlags.rawValue` keeps the device-dependent bits in its low
  16 bits [S23]: `NX_DEVICELCTLKEYMASK 0x0001`, `NX_DEVICELSHIFTKEYMASK 0x0002`,
  `NX_DEVICERSHIFTKEYMASK 0x0004`, `NX_DEVICELCMDKEYMASK 0x0008`,
  `NX_DEVICERCMDKEYMASK 0x0010`, `NX_DEVICELALTKEYMASK 0x0020`,
  `NX_DEVICERALTKEYMASK 0x0040`, `NX_DEVICERCTLKEYMASK 0x2000`.
- A `flagsChanged` event's `keyCode` names the key that changed: 56 is Left
  Shift, 60 Right Shift, 59 Left Control, 62 Right Control, 55 and 54 are Left
  and Right Command, 58 and 61 are Left and Right Option, 63 is Fn, and 57 is
  Caps Lock.
- Remappers such as Karabiner-Elements and hardware keyboards that do not report
  sides can break the device bits. That is why the brief requires menu,
  shortcut, status bar, and toolbar alternatives.
- macOS binds no system action to Control+Shift alone. The default input-source
  switch is Control+Space or Caps Lock, so the chord does not clash with it.

### 3.2 Writing direction in AppKit and TextKit 2

- `NSParagraphStyle.baseWritingDirection` sets a paragraph's base direction.
  `.natural` means "determined using rules P2 and P3 of the Unicode
  Bidirectional Algorithm" [S24]. An empty paragraph with natural direction
  falls back to the user's language, which is why this app always sets an
  explicit direction.
- `NSTextAlignment.natural` aligns left in LTR paragraphs and right in RTL
  paragraphs. Setting the base direction with natural alignment is enough to
  move the text to the correct side.
- `NSText.baseWritingDirection` and `setBaseWritingDirection(_:range:)` set the
  paragraph style for a range. The responder actions
  `makeBaseWritingDirectionLeftToRight(_:)`, `…RightToLeft(_:)`, and
  `…Natural(_:)` act on the selected paragraphs. `makeTextWritingDirection…`
  sets an *embedding* (`NSWritingDirectionAttributeName`), which is the
  rich-text equivalent of LRE and RLE and does not suit a plain-text editor.
- For a plain-text editor, direction must live in the paragraph style of
  **every** paragraph and in `typingAttributes` and `defaultParagraphStyle`.
  Otherwise new text typed at the end reverts to natural direction.
- TextKit 2 (`NSTextLayoutManager`) has been the default for `NSTextView` since
  macOS 13. Touching `textView.layoutManager` silently switches the view to
  TextKit 1 [S25]. The app must only use `textLayoutManager`.
- TextKit 2 lays out only the visible viewport, which makes large documents
  workable. It uses visual caret movement for left and right arrows (in an RTL
  paragraph Left moves logically forward), logical `deleteBackward:`, and a
  single caret with affinity at direction boundaries instead of TextKit 1's
  split caret [S25].
- Plain text is laid out with the full UAX #9 algorithm [S26] by Core Text, so
  mixed Hebrew, English, numbers, and punctuation render correctly once the
  paragraph's base direction is right. Neutrals at the boundaries
  (parentheses, `.`, `-`) resolve to the paragraph direction, which is the main
  source of surprise. Directional marks (LRM, RLM) and isolates (LRI, RLI, FSI,
  PDI) are the user's tools for those cases.

### 3.3 Keyboard input sources

The Text Input Sources API in Carbon's HIToolbox is public:
`TISCopyCurrentKeyboardInputSource`, `TISCreateInputSourceList`,
`TISSelectInputSource`, `kTISPropertyInputSourceLanguages`, and the distributed
notification `kTISNotifySelectedKeyboardInputSourceChanged`. It works inside the
sandbox without permissions. This app uses it only behind two opt-in settings.

### 3.4 Fonts

SF Mono, the system monospaced font, has **no Hebrew glyphs**. Core Text falls
back to a proportional Hebrew face, which renders but breaks the column grid.
Courier New on macOS includes Hebrew (checked with `NSFont.coveredCharacterSet` on macOS 27: it is the only installed fixed-pitch face with Hebrew). The app adds a Hebrew-capable cascade to
the default font and checks the coverage at runtime (see `design.md`).

## 4. Where macOS conventions win

Rule: keep Notepad's look and behaviour, and follow macOS for system integration.

| Area | Choice |
|------|--------|
| Shortcut modifier | ⌘ replaces Ctrl throughout. |
| Shortcuts that clash with macOS | Replace is ⌘⌥F (⌘H is Hide). Go to line is ⌘L (⌘G is Find Next on macOS). Find next/previous are ⌘G/⇧⌘G plus F3/⇧F3. Redo is ⇧⌘Z. Quit is ⌘Q. |
| New tab | ⌘N opens a new tab, as Ctrl+N does in Notepad. ⇧⌘N opens a new window. ⌘T also opens a new tab. |
| Menu bar | The global macOS menu bar with File, Edit, Format, View, Window, Help. The in-window menu row becomes a slim toolbar row with the direction buttons and a gear on the right. |
| Tabs | A custom tab strip in the title bar area, Notepad style. Native `NSWindow` tabbing is turned off because it cannot show unsaved dots inside the tab or put a `+` next to the last tab, and it is harder to restore. |
| Open and save | Standard `NSOpenPanel` and `NSSavePanel` with an encoding accessory. |
| Settings | A macOS Settings window (⌘,), plus the gear in the toolbar row. |
| Full screen, Services, Look Up (⌃⌘D), Writing Tools, dictation | Provided by `NSTextView` and `NSWindow` for free. Apple Intelligence Writing Tools are disabled because the brief excludes AI features. |
| Dark mode | Follows the system, with a Light/Dark override, as Notepad does. |
| Recent files | File → Open Recent, the macOS name. |
| Printing | The standard macOS print panel. |

## 5. Feature checklist

Status at the 1.0.0 release; [parity.md](parity.md) has the details.

**Must**

- [x] Tabs: new, close, reorder by drag, unsaved dot, context menu (close others, to the right)
- [x] New, Open, Save, Save As, Save All, Print, Open Recent, Close Tab, Close Window
- [x] Session restore of all tabs, including unsaved text, after quit or crash
- [x] Undo and redo per tab
- [x] Find, Find next and previous, Replace, Replace all, match case, wrap around, whole word, regex
- [x] Go to line
- [x] Insert time and date (F5) and `.LOG`
- [x] Zoom in, out, reset, ⌘-scroll, with the percentage in the status bar
- [x] Word wrap and status bar toggles
- [x] Status bar: Ln/Col, characters (with selection), zoom, line ending picker, encoding picker, direction
- [x] Encodings: UTF-8 with and without BOM, UTF-16 LE and BE, ANSI, Windows-1255, ISO-8859-8; detection; Reopen with encoding
- [x] Line endings CRLF, LF, CR: detected, kept, switchable
- [x] Direction: chords (fire on release, cancelled by other keys), menu items, rebindable shortcuts, status bar toggle, toolbar button, chord off switch
- [x] Whole-document direction with immediate caret, alignment, and flow change
- [x] Insert Unicode control characters (LRM, RLM, LRE, RLE, PDF, LRO, RLO, LRI, RLI, FSI, PDI, ZWJ, ZWNJ, ALM)
- [x] Direction per tab, persisted in the session, plus a default direction for new documents
- [x] Light and dark mode with override; font chooser; Hebrew-capable default font
- [x] Settings window
- [x] Sandboxed, hardened runtime, zero permission prompts

**Should**

- [x] Auto direction per paragraph (first strong character), opt in
- [x] Input source follows direction, and direction follows input source, opt in
- [x] VoiceOver announcements of direction changes, accessibility labels
- [x] Spell check and autocorrect toggles
- [x] Open files from Finder, Dock, and drag and drop; default app for .txt
- [x] Large files: 100 MB opens without freezing, with a 1 GB limit like Notepad's
- [x] Original app icon, About panel

**Could**

- [x] Show Unicode control characters
- [ ] Drag a tab out into a new window
- [x] Alt+X style hex-to-character conversion (⌃⌥X)
- [x] Page setup with header and footer codes
