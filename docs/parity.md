# Parity with Windows 11 Notepad

This document lists how Notepad for macOS compares with Windows 11 Notepad,
feature by feature. The Windows behaviour comes from the sources in
[research.md](research.md); I had no Windows machine, so the comparison is
against those sources, not against side-by-side screenshots. Where a source was
missing, the item says so.

Legend: **Same**: behaves as on Windows. **Adapted**: same feature, changed to
follow a macOS convention. **Added**: not in Windows Notepad. **Missing**: not
built. **Excluded**: left out on purpose.

## Writing direction

| Feature | Windows 11 | This app | Status |
|---|---|---|---|
| LTR chord | Ctrl + Left Shift | Ctrl + Left Shift | Same |
| RTL chord | Ctrl + Right Shift | Ctrl + Right Shift | Same |
| Which Ctrl | Either Ctrl works; the Shift side decides | Same by default (the *Either Ctrl* setting). Settings also offer *Same side only* (Left Ctrl + Left Shift, Right Ctrl + Right Shift). | Same, plus an option |
| When it fires | Quick press and release; another key cancels | Fires on release. Any other key, modifier, mouse click or focus loss cancels it. Holding longer than 1.5 s cancels it. Repeats within 120 ms are ignored. | Same |
| Detection | Raw keyboard input | Local `NSEvent` monitor on `.flagsChanged`, device-dependent bits. No event tap, no permission prompt. | Adapted |
| Scope | Whole document ("Right-to-left reading order") | Whole document by default. Opt-in *Auto direction per paragraph* (first strong character, UAX #9 P2/P3). | Same, plus an option |
| Alignment | Follows direction | Follows direction | Same |
| Turning the chords off | Not possible | Format menu and Settings switch | Added |
| Menu command | Context menu *Right-to-left reading order* | Format → Left to Right (⌃⌘L), Right to Left (⌃⌘R), Toggle Direction (⌃⌘T). Shortcuts can be changed in Settings; the recorder refuses combinations macOS reserves. | Adapted |
| Status bar indicator | None | `LTR →` or `← RTL`, click to switch | Added |
| Toolbar buttons | None | LTR and RTL buttons in the toolbar row | Added |
| Direction per tab, saved in the session | n/a (one direction per window) | Yes, plus a default direction for new documents | Added |
| Insert Unicode control character | Context menu, 10 characters | Format menu and editor context menu: LRM, RLM, ALM, LRE, RLE, PDF, LRO, RLO, LRI, RLI, FSI, PDI, ZWJ, ZWNJ | Same, plus ALM, ZWJ, ZWNJ |
| Show Unicode control characters | Context menu toggle | View menu, editor context menu, and Settings. Each character is marked where it sits with a thin line and a symbol: ▸ left to right (LRM, LRE, LRO, LRI), ◂ right to left (RLM, ALM, RLE, RLO, RLI), ■ pop (PDF, PDI), ◆ FSI, ● ZWJ and ZWNJ. The marks are drawn behind the text and take no space, so the layout does not change. | Adapted |
| Keyboard layout follows direction (and the reverse) | No | Opt-in, off by default, public TIS APIs | Added |
| VoiceOver announcement of direction changes | Not documented | Yes, can be turned off | Added |

### Caret movement

Windows Notepad moves the caret *visually*: Right always moves right on the
screen. This app moves it *logically*: in an LTR paragraph Right moves forward
through the text, in an RTL paragraph Right moves backward, and inside an
embedded run of the other direction the caret follows the text order (as in
Word's *Logical* cursor setting). Shift + arrow extends the selection one
character at a time, without gaps.

The reason is a TextKit 2 bug on macOS 14 and 15: its visual movement skips
caret positions where the direction changes. In `abc שלום 123`, Right jumps
from offset 3 to offset 9, and even `moveForward` skips the position between
the space and the first Hebrew letter. Some positions could not be reached at
all, and Backspace sometimes did nothing there. The app therefore does its own
logical movement and deletion by composed character and by word. Up, Down,
Home, End and clicks still use the system.

**Status: Adapted.**

### How the chords were verified

- **Unit tests (NotepadCore):** the state machine against recorded event
  sequences: both chords, both matching modes, each Shift pressed first, held
  too long, other keys, other modifiers, Caps Lock, Fn, wrong-side pairs,
  repeats and debounce, flags with no device bits.
- **Hosted tests (NotepadTests):** real `NSEvent` objects posted into the
  running app's event queue and delivered by `NSApp.sendEvent`. This checks the
  local monitor, decoding the device bits, and the change of the active tab's
  direction.
- **UI test with CGEvent (NotepadUITests):** `testPhysicalChordViaCGEvent`
  posts the chord through the HID event tap, as a real keyboard would. macOS
  only allows this when the test runner has the Accessibility permission. On
  the development machine it does not, so **the test was skipped and the chord
  is not verified end to end by an automated test**. To run it, add the
  `NotepadUITests-Runner` app under *System Settings → Privacy & Security →
  Accessibility*.
- **By hand:** on December 20, 2026, the release build on a MacBook logged
  Ctrl + Left Shift firing LTR. The key in the Right Ctrl position reported
  itself as Right Option, which led to the Right Option setting below.

### MacBook keyboards

The built-in keyboard of every MacBook, and Apple's other keyboards, have
only a left Control key. The key where a PC keyboard has Right Control is
**Right Option**, so by default Right Option counts as Right Control in the
chords: Right Option + Right Shift gives RTL with the same hand position as on
Windows, in both matching modes. Left Ctrl + Right Shift also gives RTL in
the default *Either Ctrl* mode. The Right Option behavior can be turned off in
Settings. Typing ⌥⇧ characters is not affected, because a chord only fires
when no other key was pressed while it was held.

## Tabs and windows

| Feature | Windows 11 | This app | Status |
|---|---|---|---|
| Tabs in the title bar, `+` after the last tab | Yes | Yes | Same |
| Unsaved dot in the tab | Yes | Yes | Same |
| Drag to reorder | Yes | Yes | Same |
| Tab context menu | Close, Close others, Close to the right | Same, plus Show in Finder and Copy Path for saved files | Same, plus extras |
| Drag a tab out into a new window | Yes | No | **Missing** |
| Next / previous tab | Ctrl+Tab, Ctrl+Shift+Tab | ⌃Tab, ⌃⇧Tab, and ⌘1 to ⌘9 | Same, plus ⌘1 to ⌘9 |
| New window | Ctrl+Shift+N | ⇧⌘N | Adapted |
| Session restore, unsaved text included | Yes | Yes, after quit or crash. Written one second after each change and again on quit. | Same |
| Native macOS window tabbing | n/a | Turned off, because it cannot show the unsaved dot inside the tab | Adapted |

## File

| Feature | Windows 11 | This app | Status |
|---|---|---|---|
| New tab | Ctrl+N | ⌘N | Adapted |
| Open, Save, Save As | Ctrl+O, Ctrl+S, Ctrl+Shift+S | ⌘O, ⌘S, ⇧⌘S, with standard panels and an encoding choice | Adapted |
| Save All | Ctrl+Alt+S | ⌥⌘S | Adapted |
| Recent files | Yes | File → Open Recent | Adapted |
| Page setup, Print | Yes | Standard macOS panels | Adapted |
| Page setup header and footer codes (`&f`, `&p`, `&d`, `&t`, `&l`, `&c`, `&r`, `&&`) | Yes | Header and Footer fields in Page Setup, with the same codes and defaults | Same |
| Close tab, Close window | Ctrl+W, Ctrl+Shift+W | ⌘W, ⇧⌘W | Adapted |
| Prompt to save on close | Yes | Yes | Same |
| Open from the file manager, drag and drop | Yes | Finder, the Dock icon, and dropping files on the window | Same |
| File size limit | 1 GB | 1 GB. Spell check is turned off above 20 MB. | Same |
| `.LOG` time stamp on open | Yes | Yes | Same |

## Edit

| Feature | Windows 11 | This app | Status |
|---|---|---|---|
| Undo, Redo | Ctrl+Z, Ctrl+Y, per tab | ⌘Z, ⇧⌘Z, per tab | Adapted |
| Cut, Copy, Paste, Delete, Select All | Yes | Yes | Same |
| Find | Ctrl+F, bar in the window | ⌘F, bar in the window | Same |
| Find next / previous | F3, Shift+F3 | F3, ⇧F3, plus ⌘G, ⇧⌘G | Same, plus extras |
| Replace, Replace All | Ctrl+H | ⌥⌘F (⌘H hides the app on macOS) | Adapted |
| Match case, wrap around | Yes | Yes | Same |
| Whole word | Not in all versions | Yes | Added |
| Regular expressions | No | Yes (`NSRegularExpression` syntax) | Added |
| Go to line | Ctrl+G | ⌘L (⌘G is Find Next on macOS) | Adapted |
| Time/Date | F5 | F5 | Same |
| Font | Edit → Font | Format → Font (⌘T), the macOS font panel | Adapted |
| Search with Bing | Yes | No | Excluded (online service) |
| Spell check and autocorrect | Yes | Yes, both can be turned off | Same |
| Hex code to character (Alt+X, from WordPad and Word) | Alt+X | Edit → Convert Unicode Code (⌃⌥X): `5D0` or `U+05D0` before the caret becomes `א`, and a character becomes its code. ⌥X types `≈` on a Mac, so Control is added. | Adapted |

## View

| Feature | Windows 11 | This app | Status |
|---|---|---|---|
| Zoom in, out, restore | Ctrl+Plus, Ctrl+Minus, Ctrl+0 | ⌘+, ⌘−, ⌘0 | Adapted |
| Zoom with the mouse wheel | Ctrl+wheel | ⌘+scroll and trackpad pinch | Adapted |
| Zoom level in the status bar | Yes | Yes | Same |
| Word wrap | Yes | Yes (⌥⌘Z) | Same |
| Status bar on/off | Yes | Yes | Same |
| Toolbar row on/off | n/a | Yes | Added |

## Status bar

| Item | Windows 11 | This app | Status |
|---|---|---|---|
| Ln, Col | Yes | Yes | Same |
| Characters, with the selection count | Yes | Yes. Up to 300,000 UTF-16 units it counts what a reader sees as characters; above that it counts UTF-16 units so the count stays instant. | Same |
| Zoom | Yes | Yes | Same |
| Line ending, as a picker | Yes | Yes | Same |
| Encoding, as a picker with Reopen | Yes | Yes | Same |
| Writing direction | No | Yes | Added |

## Encodings and line endings

| Feature | Windows 11 | This app | Status |
|---|---|---|---|
| UTF-8, UTF-8 with BOM, UTF-16 LE, UTF-16 BE | Yes | Yes | Same |
| ANSI | The system code page | The code page for the preferred language: Windows-1255 for Hebrew, otherwise Windows-1252 | Adapted |
| Windows-1255, ISO-8859-8 | Through "ANSI" on a Hebrew system | Listed by name | Added |
| Detection | BOM, then heuristics | BOM, then BOM-less UTF-16, then strict UTF-8, then Windows-1255 or ISO-8859-8 when most high bytes are Hebrew letters, then Windows-1252 | Same idea |
| Reopen with encoding | Yes | Yes | Same |
| CRLF, LF, CR: detected, kept, switchable | Yes | Yes. Mixed endings are noted and normalized on save. | Same |
| Default for new files | UTF-8, CRLF | UTF-8, LF (the macOS convention). Both can be changed in Settings. | Adapted |

## Appearance and settings

| Feature | Windows 11 | This app | Status |
|---|---|---|---|
| Light, dark, follow the system | Yes | Yes | Same |
| Default font that can show Hebrew | Consolas, with font fallback | SF Mono, with Courier New, then Arial Hebrew, for Hebrew. No installed monospaced font has both Latin and Hebrew in one design, so Hebrew is drawn in Courier New to keep columns aligned. | Adapted |
| Settings page | In the window | A macOS Settings window (⌘,) and the gear button | Adapted |
| Keyboard shortcut list | No | Help → Keyboard Shortcuts (⌘/) | Added |

## Excluded

| Feature | Reason |
|---|---|
| Copilot, Rewrite, Summarize, Write | The brief excludes AI and cloud features. Apple Writing Tools are turned off in the editor for the same reason. |
| Markdown formatting, tables | Recent Notepad versions render a Markdown subset. The brief asks for a plain-text Notepad. |
| Microsoft account sign-in, Search with Bing | Online services. |
| Microsoft icons, fonts and names | Not allowed. The app uses SF Symbols and an original icon. |

## Other gaps

- **Tab switching** was not timed. Switching swaps in a text view that already
  exists, without reloading or laying out text again.
- **Performance** was measured on a Debug build of the app with NotepadCore
  optimized, on an M2 Pro. See [development.md](development.md#performance) for the numbers.
