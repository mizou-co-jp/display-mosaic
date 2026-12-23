# CLAUDE.md

## Development Rules

1. **Always create a branch and open a PR** — Never commit directly to `main`. Create a feature branch (e.g., `feature/xxx`, `fix/xxx`) and open a Pull Request for review.
2. **Tag releases on the branch** — When releasing, tag the commit with the version number (e.g., `v1.0.1`) before merging.

## Project Overview

- macOS menu bar app that applies mosaic effects to the entire display
- Bundle ID: `jp.co.mizou.DisplayMosaic`
- Minimum deployment target: macOS 13.0 (Ventura)
- Pure AppKit + SwiftUI hybrid (no storyboards)
- Entry point: `main.swift` (not SwiftUI App lifecycle)

## Build

```bash
xcodebuild -scheme DisplayMosaic -configuration Release build
```

## Checks

```bash
./scripts/check.sh
```

Runs the overlay, filter and idle logic without showing a window or capturing the screen. Screens, capture and the Esc hot key are replaced through `MosaicOverlayManager.Environment`.

## Key Architecture Notes

- `NSApplication.delegate` is `weak` — the `AppDelegate` must be held by a global variable in `main.swift`
- Overlay windows must use `orderOut()` instead of `close()` to avoid process termination
- `activate()` covers every display with an opaque window first, then captures and swaps in the mosaic image. A failed capture must keep the cover — never leave a display visible while `isActive` is true
- Overlay windows are `.nonactivatingPanel`, so the frontmost app does not change. Esc is also registered as a hot key, only while the mosaic is on
- Capture uses ScreenCaptureKit on macOS 14+, `CGWindowListCreateImage` on macOS 13
- The version lives only in `project.pbxproj` (`MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`); `Info.plist` refers to it
- Menu bar icon uses a template image from Asset Catalog (`MenuBarIcon`)
- Login item uses `SMAppService.mainApp`
