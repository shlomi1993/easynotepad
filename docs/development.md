# Development

## Building

You need macOS 14 or later, Xcode 16 or later, and
[XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
xcodegen                  # generate Notepad.xcodeproj from project.yml
open Notepad.xcodeproj
```

Or build from the command line:

```sh
xcodebuild -project Notepad.xcodeproj -scheme Notepad -destination 'platform=macOS' build
```

If `xcode-select` points to the Command Line Tools, put
`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` before each command.

Run `xcodegen` again after adding or removing source files.

## Common tasks

| Task | Command |
|---|---|
| All tests | `xcodebuild -project Notepad.xcodeproj -scheme Notepad -destination 'platform=macOS' test` |
| Tests without the UI tests | add `-only-testing:NotepadCoreTests -only-testing:NotepadTests` |
| Lint | `xcrun swift-format lint --strict -r Notepad NotepadCore NotepadTests NotepadUITests` |
| Zip and disk image in `dist/` | `scripts/release.sh` |
| Screenshots in `docs/screenshots/` | `scripts/screenshots.sh` |
| App icon | `scripts/make-icon.sh` |

## Publishing a release

1. Set `MARKETING_VERSION` in `project.yml`, for example to `1.0.1`, and merge
   to `main`.
2. Push a matching tag:

   ```sh
   git tag v1.0.1
   git push origin v1.0.1
   ```

The release workflow builds a universal app (Apple silicon and Intel),
launches it once to make sure it starts, and publishes a GitHub Release with the disk image, the zip and their SHA-256
checksums. It stops if the tag and `MARKETING_VERSION` differ.

The build is signed ad hoc with the hardened runtime. It is not notarized,
because that needs an Apple Developer account. An ad hoc signature has no Team
ID, so the app has the `com.apple.security.cs.disable-library-validation`
entitlement: without it, the hardened runtime refuses to load the embedded
NotepadCore framework and the app quits at launch. Debug builds never show
this, because Xcode adds `get-task-allow`, which turns library validation off.
That is why `scripts/release.sh` launches the Release build before packaging
it.

## Project layout

| Path | What it holds |
|---|---|
| `NotepadCore/` | A framework with no UI: the chord state machine, modifier decoding, bidi analysis, encodings, line endings, search and session storage. |
| `Notepad/` | The app: SwiftUI windows, the tab bar, the status bar, Settings, and the `NSTextView` editor. |
| `NotepadCoreTests/`, `NotepadTests/`, `NotepadUITests/` | Unit tests, tests hosted in the app, and UI tests. |
| `scripts/` | Release, screenshot and icon scripts. |
| `docs/` | [research.md](research.md), [design.md](design.md), [parity.md](parity.md), and [prompt.md](prompt.md), the prompt the project was built from. |

## Tests

There are 223 tests:

- **142 core unit tests**, including a corpus of mixed-direction text.
- **72 tests hosted in the app.** They cover TextKit 2 layout, bidi, the chord
  monitor, editor features and performance.
- **9 UI tests.** One of them is skipped unless the test runner has the
  Accessibility permission (see below).

Line coverage is 98.2% for NotepadCore and 56.5% for the app target.

CI runs lint, the unit and hosted tests, a release build and the UI tests on
every push.

### Testing the chords

Unit tests cover the chord state machine, and hosted tests send real `NSEvent`
key events through the app. Only one UI test presses the keys as hardware
events, and it needs the Accessibility permission for `NotepadUITests-Runner`
(System Settings → Privacy & Security → Accessibility). Without that
permission it is skipped, so the chords are not tested end to end by default.

### Performance

Measured on an M2 Pro, with a Debug build of the app and NotepadCore optimized:

| Target | Result |
|---|---|
| Typing in a 10 MB file, under 16 ms | median 1.3 ms, 95th percentile 1.9 ms |
| Find in 50 MB, under 1 s | 529 ms plain text, 276 ms regular expression |
| Open 100 MB without freezing | 453 ms to read and decode, 375 ms to show |
| Switch direction in 100 MB | under 1 ms |
