# Working on HoldEdge

A macOS menu bar app. While a key is held (Right ⌘ by default) the trackpad becomes a control pad:
sliders on the left, right and bottom edges, a row of buttons along the top, and shapes drawn in
the middle. It is a Swift package that builds with the Command Line Tools alone.

## Layout

```
Sources/HoldEdgeCore   Zones, sliders, shape matching, settings. Foundation only, no UI.
Sources/HoldEdge
  Input/              The hold key, raw touches, and keeping the pointer still.
  Actions/            Volume, brightness, media keys, shortcuts, opening things.
  Display/            What appears at the bottom of the screen during a gesture.
  Settings/           The Settings window.
  App/                PadController (connects everything), menu bar item, permission, diagnostics.
```

`make` lists every command. `make test` runs the tests; do not use bare `swift test`, which without
Xcode intermittently fails to find the testing plugin.

## Things that will trip you up

- **Do not write `@State`.** From the macOS 27 SDK it is a macro that ships only with Xcode. Use
  `@ViewState` (`App/ViewState.swift`). For the same reason use `ObservableObject`, not
  `@Observable`, and do not use `#Preview`.
- **Tests use Swift Testing** (`import Testing`, `@Test`, `#expect`), not XCTest.
- **The code compiles in Swift 6 mode.** Types that touch UI are `@MainActor`.
- **Touches come from a private framework** (`Input/TouchReader.swift`) and brightness from another.
  Open them by name and handle every failure; never link to them.
- **The pointer is frozen while the key is held.** Any new way for a gesture to end must go through
  `HoldKeyMonitor.release`, which unfreezes it.
- **Do not make the display panel `.stationary`.** After being hidden it can then come back on the
  desktop only, and full-screen apps never show it. The window server still reports it as on screen,
  so check by eye in an app that was already full screen.
- **Rebuilding changes the app's identity** (it is ad-hoc signed), so macOS may ask for
  Accessibility access again. If the switch is on but the app says it has no access, remove HoldEdge
  from the list in System Settings and add it again.

## The website

`docs/index.html` is the whole site: one file, no build step and nothing loaded from elsewhere. GitHub
Pages serves the `docs/` folder at https://majorabdullah.github.io/holdedge/. Open the file in a browser
to work on it. Check it in light and dark, and at phone width.

The trackpad on it copies what the app shows (`Display/DisplayView.swift`), so change them together. The
pictures ending in `.webp` are smaller copies of the `.png` ones the README uses.

## Releasing

1. Raise both versions in `Resources/Info.plist`, and run `make test`. On the website, change the version
   under the download button and in the structured data, and add an entry to What's new.
2. Run `make dist` to build `build/HoldEdge.dmg`.
3. Once `development` is merged into `main`, publish a GitHub release tagged `v<version>` on `main` with
   that file attached. Keep the name `HoldEdge.dmg`: the website and README link to the newest one by name.

## Conventions

- Doc comments say why, not what. No force unwraps where a value can really be missing.
- User-facing text is in plain words, in English, beside the view that shows it.
- Logic that can be tested without a window belongs in `HoldEdgeCore`.
- `HOLDEDGE_DUMP_UI=<dir>` saves a picture of every view and quits. Add new views to it.
- `HOLDEDGE_LOG=1` prints key, touch and action events. Both keep settings in memory only.
