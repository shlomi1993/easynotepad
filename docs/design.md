# Design: Notepad for macOS

This document describes the design that `research.md` led to. It covers the
modules, the direction feature, the editor, encodings, session restore, and the
milestones.

## 1. Goals and non-goals

**Goals.** Windows 11 Notepad's layout and behaviour on macOS. Writing direction
is first class: the Windows chords, plus menus, shortcuts, status bar, and
toolbar. Plain text only. No permission prompts. Large files stay responsive.

**Non-goals.** Rich text, Markdown formatting, AI features, cloud features,
plug-ins.

## 2. Modules

```
┌───────────────────────────── Notepad.app (UI) ─────────────────────────────┐
│ SwiftUI: App + Commands (menus), Settings scene, TabBar, Toolbar row,      │
│          StatusBar, FindBar, Go To sheet, dialogs                           │
│ AppKit:  WindowController (NSWindow + NSHostingView), EditorTextView        │
│          (NSTextView, TextKit 2), EditorScrollView (⌘-scroll zoom),         │
│          ChordMonitor (NSEvent local monitor), InputSourceSwitcher (TIS),   │
│          Printing, open/save panels                                         │
│ Glue:    AppModel, WindowModel, TabModel, Preferences                       │
└───────────────────────────────┬─────────────────────────────────────────────┘
                                │ depends on
┌───────────────────────────────▼─────────────────────────────────────────────┐
│ NotepadCore.framework: Foundation only, no AppKit, no SwiftUI               │
│  Direction/  WritingDirection, DirectionChordDetector (pure state machine), │
│              ModifierKeys (device-bit decoding), BidiAnalyzer (first strong │
│              char, P2/P3), UnicodeControlCharacter                          │
│  Text/       TextEncoding, EncodingDetector, TextCodec, LineEnding,         │
│              LineIndex (Ln/Col), TextStatistics                             │
│  Search/     SearchOptions, SearchEngine (plain, whole word, regex,         │
│              wrap, direction, replace, replace all)                         │
│  Session/    SessionSnapshot (Codable), SessionStore (atomic files),        │
│              RecentFiles                                                    │
│  Misc/       DateStamp (F5, .LOG), Zoom                                     │
└─────────────────────────────────────────────────────────────────────────────┘
```

`NotepadCore` holds every rule that can be tested without a window. The app
layer translates AppKit events into Core inputs and Core outputs into AppKit
calls.

Targets (XcodeGen, `project.yml`):

| Target | Kind | Tests |
|--------|------|-------|
| `NotepadCore` | framework | `NotepadCoreTests` (logic tests, no host app) |
| `Notepad` | app | `NotepadTests` (hosted: TextKit 2 bidi and editor behaviour) |
| | | `NotepadUITests` (XCUITest) |

## 3. The direction feature

### 3.1 Model

```swift
public enum WritingDirection: String, Codable { case leftToRight, rightToLeft }
public enum DirectionMode: String, Codable { case document, autoPerParagraph }
```

Each tab has a `direction` (the document direction) and shares the global
`DirectionMode` preference. In `document` mode every paragraph gets the tab's
direction. In `autoPerParagraph` mode each paragraph gets
`BidiAnalyzer.firstStrongDirection(paragraph) ?? tab.direction`. That is UAX #9
rules P2 and P3, with the document direction as the higher-level default for
paragraphs that have no strong character (empty lines, numbers only, a line that
starts with neutrals and has nothing else).

### 3.2 Chord detector (pure state machine)

Input:

```swift
public enum ChordInput {
    case modifiersChanged(ModifierKeys, at: TimeInterval) // physical keys held now
    case keyDown(at: TimeInterval)                        // any non-modifier key, including repeats
    case pointerDown                                      // mouse or trackpad click
    case reset                                            // focus lost, app resigned active
}
public struct ModifierKeys: OptionSet { leftControl, rightControl, leftShift, rightShift,
                                        leftOption, rightOption, leftCommand, rightCommand, function }
```

Output: `DirectionCommand?` (`.setLeftToRight` or `.setRightToLeft`).

States:

```
           Ctrl+Shift down (exactly one Ctrl pairing,
           one Shift, nothing else)
  idle ───────────────────────────────▶ armed(side, since)
   ▲                                      │  │
   │  all keys released                   │  │ release of Ctrl or Shift while armed,
   │                                      │  │ held ≤ maxHold, ≥ debounce since last fire
   │   ◀──────── cancelled ◀──────────────┘  ▼
   │     (other key, other modifier,       fire(command) → spent
   │      pointer, reset, both Shifts,
   │      timeout, ambiguous sides)
   └───────────────────────── spent / cancelled: wait until no
                              Ctrl and no Shift are held
```

Rules:

1. **Arm** when exactly one Control and exactly one Shift are down and no other
   modifier (Option, Command, Fn) is held. The side is resolved by the matching
   mode:
   - `windowsCompatible` (the default): the **Shift** side decides. Left Shift
     gives LTR and Right Shift gives RTL, with either Control. This is the
     documented Windows rule.
   - `sameSideOnly`: Left Ctrl+Left Shift gives LTR, Right Ctrl+Right Shift gives
     RTL, and wrong-side pairs never arm.
   Both Controls, or both Shifts, never arm. Right Option counts as Right
   Control (setting, on by default), because Mac keyboards have Right Option
   where PC keyboards have Right Control.
2. **Fire** on the first release of the Control or the Shift while armed, if the
   chord was held for at most `maxHold` (1.5 s) and the last fire was at least
   `debounce` (120 ms) earlier.
3. **Cancel** while armed on any non-modifier key (the arrow in Ctrl+Shift+→,
   letters, repeats), any extra modifier, a second Shift or Control, a pointer
   click, or `reset`. A cancelled or fired chord cannot fire again until both
   Control and Shift are released. Releasing one key and pressing it again
   while the other is still held re-arms the chord, which matches a deliberate
   second press.
4. Caps Lock is a lock state, not a held key, so it is ignored.

The detector reads only `ModifierKeys` and timestamps, so the tests feed it
synthetic sequences. The AppKit layer decodes `NSEvent.modifierFlags.rawValue`
device bits (`NX_DEVICE…KEYMASK`, values copied into Core and checked against
`IOLLEvent.h` in a hosted test). When the device bits are all zero (some
virtual or remapped keyboards), the layer falls back to tracking `keyCode`s from
`flagsChanged` events.

### 3.3 Detection in the app

`ChordMonitor` installs one `NSEvent.addLocalMonitorForEvents(matching:
[.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown])`.
It never consumes events. It resets on `NSApplication.didResignActiveNotification`
and on key-window changes. A fired command goes to the key window's active tab
only when its text view is first responder or the window's main content is key,
so the chord never fires from inside the Settings window's shortcut recorder.
No global monitor and no event tap are used, so there are no Accessibility or
Input Monitoring prompts.

### 3.4 All the ways to change direction

| Path | Default |
|------|---------|
| Chord | Ctrl+Left Shift → LTR, Ctrl+Right Shift → RTL (setting: off, Windows-compatible, same side only) |
| Format menu | *Left to Right* ⌃⌘L, *Right to Left* ⌃⌘R, *Toggle Direction* ⌃⌘T (all rebindable in Settings; none of these clash with a macOS system shortcut) |
| Status bar | A button showing `→ LTR` or `RTL ←`. Clicking it toggles. |
| Toolbar row | Two buttons with SF Symbols `text.alignleft` and `text.alignright`, highlighted for the current direction |
| Context menu | *Right-to-left reading order* (a checkbox, as in Notepad) and *Insert Unicode control character* |

Each path calls `TabModel.setDirection(_:)`. That method:

1. sets the tab's direction (and marks the session dirty, not the document,
   because direction is not stored in a plain-text file),
2. applies the paragraph styles (see 3.5),
3. updates the status bar and toolbar through `@Published` properties,
4. posts a VoiceOver announcement ("Right to left") with high priority,
5. if *Switch keyboard with direction* is on, selects a matching input source.

### 3.5 Applying direction to TextKit 2

- The paragraph style has `baseWritingDirection` set explicitly to LTR or RTL
  and `alignment = .natural`, so the alignment follows the direction.
- In document mode the style goes on the whole text storage (one attribute
  run), on `typingAttributes`, on `defaultParagraphStyle`, and on
  `textView.baseWritingDirection`. The change is wrapped in
  `beginEditing`/`endEditing` and kept out of the undo stack, because Notepad
  treats reading order as a view setting and not an edit.
- In auto mode a `NSTextStorageDelegate` re-resolves only the paragraphs touched
  by each edit, so typing stays O(paragraph).
- The caret is redrawn by `updateInsertionPointStateAndRestartTimer`, and the
  view scrolls to keep the selection visible, so the change shows at once.
- The text view never touches `layoutManager`, so it stays on TextKit 2.
- Horizontal caret movement is logical, not visual. TextKit 2's own movement
  skips caret positions where the direction changes, so `EditorTextView` moves
  by composed character or word and maps Left/Right to backward/forward by the
  direction of the caret's paragraph. Backspace and Delete fall back to a
  logical range when TextKit 2 leaves the text unchanged. Details in
  [parity.md](parity.md#caret-movement).

### 3.6 Input source following (opt in)

`InputSourceSwitcher` uses the TIS APIs. For RTL it selects the first enabled
keyboard source whose languages include `he`, `ar`, `fa`, `ur`, or `yi`,
preferring Hebrew. For LTR it selects the most recently used ASCII-capable
source. The reverse setting listens for
`kTISNotifySelectedKeyboardInputSourceChanged` and sets the active tab's
direction from the new source's primary language. A re-entrancy guard and an
"already matches" check prevent feedback loops. Both settings are off by
default.

## 4. Editor

- **Tabs as documents.** `TabModel` owns a `NSTextStorage`, an `UndoManager`, a
  `EditorTextView`, and its scroll view. Switching tabs swaps which scroll view
  is installed in the window's editor container. Nothing is rebuilt, so the
  switch is instant and undo, selection, and scroll position survive. The text
  view returns the tab's own undo manager from `undoManager(for:)`.
- **Plain text only.** `isRichText = false`, `importsGraphics = false`. Smart
  quotes, smart dashes, and text replacement are off. Spell check and
  autocorrect follow the settings, which default on, as in Windows.
- **Line endings.** Text is normalised to LF in memory, so a CRLF never splits
  the caret and Ln/Col stay simple. The detected style is restored on save.
- **Ln/Col.** `LineIndex` keeps the sorted UTF-16 offsets of line starts. It is
  updated incrementally on every edit (binary search for the line plus a shift
  of later offsets) and looked up by binary search. Col is the UTF-16 offset
  within the line plus 1. Notepad counts physical lines, not wrapped lines, and
  so does this app.
- **Zoom.** 10%–500% in 10% steps. The font point size is multiplied by the zoom
  factor. ⌘+, ⌘−, ⌘0, and ⌘-scroll (in `EditorScrollView.scrollWheel`) all
  change it, and pinch-to-zoom does too.
- **Large files.** Read and decode off the main thread, then install the string
  in one `replaceCharacters` call with the attributes preset. TextKit 2 lays out
  only the viewport. Files over 1 GB are refused with an explanation, as
  Notepad does. Files over 50 MB open with spell check paused, and with word
  wrap off for lines over 1 MB, because those are the costly paths.
- **Font.** The default is the monospaced system font (SF Mono) at 13 pt, with a
  cascade list that adds Courier New, then Arial Hebrew, for Hebrew. SF Mono has
  no Hebrew. The cascade is checked at launch with `coveredCharacterSet`. Users
  can choose any font with the standard font panel.

## 5. Encodings and line endings

```swift
public enum TextEncoding: String, Codable, CaseIterable {
    case utf8, utf8WithBOM, utf16LittleEndian, utf16BigEndian,
         windows1255, iso8859_8, windows1252, ansi   // ansi = local code page
}
```

**Detection on open** (`EncodingDetector.detect(_ data: Data)`):

1. BOM: `EF BB BF` → UTF-8 with BOM, `FF FE` → UTF-16 LE, `FE FF` → UTF-16 BE.
2. No BOM and the first 4 KB has alternating NUL bytes → UTF-16 without BOM (LE
   or BE, by which half holds the NULs). Saved back without a BOM? No: Notepad
   always writes the BOM for UTF-16, and this app does too.
3. Valid UTF-8 (strict decoding of the whole file) → UTF-8.
4. Otherwise, if most high bytes are in `0xE0–0xFA` (Hebrew letters in both
   Windows-1255 and ISO-8859-8), choose **Windows-1255**. It is a superset in
   practice and is what Windows writes. Choose ISO-8859-8 only if the file has
   no bytes in `0x80–0x9F` and also contains `0xFD`/`0xFE` (LRM and RLM in
   8859-8).
5. Otherwise → ANSI.

**ANSI** on macOS has no system code page. It maps to Windows-1255 when the
user's preferred languages start with Hebrew, Windows-1256 for Arabic, and
Windows-1252 otherwise. Settings shows which page ANSI means.

**Saving** writes exactly the stored encoding and line ending, adding a BOM only
for `utf8WithBOM` and UTF-16. Characters that the target encoding cannot hold
(for example emoji in Windows-1255) stop the save with an alert that offers
UTF-8, as Notepad does.

**Status bar.** The encoding item opens a menu with *Save with encoding* (a
change of encoding that marks the document dirty) and *Reopen with encoding*
(decodes the file bytes again, after confirming if the tab is dirty). The line
ending item switches between Windows (CRLF), Unix (LF), and Macintosh (CR) and
marks the document dirty.

**New documents** use the default encoding from Settings (UTF-8 out of the box)
and LF. Windows uses CRLF, but LF is the macOS convention and the choice can be
changed in Settings.

## 6. Session restore and autosave

Layout under `~/Library/Containers/<bundle-id>/Data/Library/Application
Support/Notepad/Session/`, mirroring Notepad's `WindowState` and `TabState`:

```
session.json          // SessionSnapshot: windows → tab ids, selection, frames
tabs/<uuid>.json      // TabSnapshot: bookmark, title, encoding, EOL, direction,
                      //   selection, zoom, dirty flag, file mtime
tabs/<uuid>.txt       // unsaved text (UTF-8), only for dirty or untitled tabs
```

- Writes are atomic (write to a temporary file, then rename) and debounced
  (1 s after the last edit). They are also flushed on resign-active and
  terminate. After a crash the last debounced state is restored.
- Saved files are referenced by **security-scoped bookmarks**, so the sandboxed
  app can reopen them after relaunch.
- If a file changed on disk while the tab is clean, the tab reloads from disk.
  If the tab is dirty, the unsaved text wins and the tab stays dirty, as in
  Notepad.
- With *Start new session and discard unsaved changes*, quitting prompts for
  each dirty tab and nothing is restored.
- Closing a dirty tab always prompts (Save, Don't Save, Cancel), as in Notepad.

## 7. UI layout (one window)

```
┌──────────────────────────────────────────────────────────────────────┐
│ ● ● ●  [ notes.txt × ][ ◉ Untitled ][ + ]                           │ title bar with tab strip
├──────────────────────────────────────────────────────────────────────┤
│ [⇤ LTR][RTL ⇥]                                          [⚙︎]          │ toolbar row
├──────────────────────────────────────────────────────────────────────┤
│                                         ┌──────────────────────────┐ │
│  editor (NSTextView, TextKit 2)         │ find ▾ [______] ↑ ↓ ⚙ × │ │ find flyout (top right)
│                                         │ replace [_____] [1][All] │ │
│                                         └──────────────────────────┘ │
├──────────────────────────────────────────────────────────────────────┤
│ Ln 1, Col 1 │ 0 characters │ 100% │ Unix (LF) │ UTF-8 │ → LTR        │ status bar
└──────────────────────────────────────────────────────────────────────┘
```

Windows are AppKit `NSWindow`s with `fullSizeContentView` and a hidden title,
hosting a SwiftUI root view. The SwiftUI `App` provides the Settings scene and
all menus through `Commands`. Menu actions go to `AppModel.shared.activeWindow`,
which follows `NSWindow.didBecomeKeyNotification`. This avoids SwiftUI's
`WindowGroup` restoration fighting the app's own session restore.

## 8. Testing

- `NotepadCoreTests`: chord sequences in both matching modes, encodings and
  round trips, EOL detection and preservation, LineIndex under random edits,
  search (plain, case, whole word, regex, Unicode, Hebrew, wrap, backward),
  replace all, session round trips, BidiAnalyzer corpus. Target ≥ 85% line
  coverage of `NotepadCore`.
- `NotepadTests` (hosted): a real `EditorTextView` on TextKit 2. The tests
  assert the base direction and alignment of every paragraph after each command,
  that typing at the end keeps the direction, caret movement and selection
  across direction boundaries, deletion, control-character insertion, the
  device-mask constants against `IOLLEvent.h`, ⌘-scroll zoom, and performance
  (typing in 10 MB, finding in 50 MB, opening 100 MB).
- `NotepadUITests`: launch, type, switch direction by menu, status bar, and
  shortcut, save, then check the bytes. The chord is posted with `CGEvent`s
  carrying device-dependent flags. If macOS refuses synthetic events for the
  test runner, the test is skipped with a message and `parity.md` says so.

## 9. Milestones

Each milestone ends with a running, committed app.

1. **M1 Core.** Project scaffold, NotepadCore with full tests.
2. **M2 App shell.** Windows, tabs, editor, status bar, file open and save,
   encodings, line endings, menus.
3. **M3 Direction.** Chord monitor, menu, shortcuts, status bar, toolbar, auto
   mode, control characters, VoiceOver, input source switching.
4. **M4 Editing features.** Find and replace, go to, date and time, zoom, font,
   theme, Settings, print, recent files, spell check.
5. **M5 Session.** Session restore, autosave, crash recovery.
6. **M6 Verification.** Hosted bidi tests, UI tests, performance, screenshots,
   `parity.md`.
7. **M7 Ship.** Icon, README, CI, release script.
