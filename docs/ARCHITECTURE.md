# Jitouch Architecture

## Overview

**Jitouch** is a native macOS app (Objective-C/Cocoa) that extends the built-in multi-touch support of MacBook trackpads, the Magic Mouse and the Magic Trackpad. Users map custom gestures, and characters drawn with a finger or the mouse, to actions such as switching tabs, closing windows or changing spaces, globally or per application. It is licensed GPL-3.0-or-later.

Jitouch used to ship as a System Preferences pane with a separate helper app. It is now a single standalone app that lives in the menu bar: the gesture engine and the settings window run in one process. It currently targets macOS 10.13+; the move to macOS 13+ is planned.

## Top-level layout

- [Application/](../Application/): all source code, XIBs, assets, `Info.plist` and entitlements
- [Config/](../Config/): build settings (`Debug.xcconfig`, and the gitignored `Local.xcconfig` for local signing)
- [docs/](.): this document, [GESTURES.md](GESTURES.md) and the architecture decision records in [adr/](adr/)
- `Pods/` (generated, not tracked): CocoaPods dependencies, Sparkle for updates and CocoaLumberjack for logging
- [Jitouch.xcworkspace](../Jitouch.xcworkspace) and [Makefile](../Makefile): build entry points
- [appdmg.json](../appdmg.json): DMG layout for `make dist`
- [.github/workflows/](../.github/workflows/): CI build

## Key source files

- [Gesture.m](../Application/Gesture.m): the gesture engine, the heart of the app. See [GESTURES.md](GESTURES.md) for a walkthrough.
- [JitouchAppDelegate.m](../Application/JitouchAppDelegate.m): app lifecycle. Loads settings, checks the Accessibility permission, starts the gesture engine, manages the menu bar item (on/off, Settings, Quit) and reloads the engine after wake.
- [JitouchPref.m](../Application/JitouchPref.m): controller of the settings window (`Preferences.xib`). It also still contains the LaunchAgent code that starts Jitouch at login.
- [TrackpadTab.m](../Application/TrackpadTab.m), [MagicMouseTab.m](../Application/MagicMouseTab.m), [RecognitionTab.m](../Application/RecognitionTab.m): the per-device settings tabs: gesture lists, per-app command tables and options.
- [GesturePreviewView.m](../Application/GesturePreviewView.m): animated illustrations of each gesture in the settings window.
- [Settings.m](../Application/Settings.m): reads and writes the settings in `~/Library/Preferences/<bundle ID>.plist` via `CFPreferences`, and creates the defaults on first launch.
- [KeyUtility.m](../Application/KeyUtility.m): key code handling and synthesized keystrokes for custom shortcuts.
- [CursorWindow.m](../Application/CursorWindow.m), [GestureWindow.m](../Application/GestureWindow.m): on-screen overlays, the move/resize cursor and the drawn character path.
- [AutoSetDelegate.m](../Application/AutoSetDelegate.m): the character recognition options sheet, including automatic calibration of the index-to-ring-finger distance by reading the trackpad directly.

## How it fits together

1. At launch, the app delegate loads the settings and creates a `Gesture` instance.
2. The gesture engine registers frame callbacks with the private MultitouchSupport framework for every trackpad and Magic Mouse, and installs a Quartz event tap for mouse and scroll events. The event tap needs the Accessibility permission.
3. Per-frame detectors and the character recognizer turn touches into gesture names, and `dispatchCommand` maps each name through the per-app, per-device settings to a built-in action or a synthesized keystroke. See [GESTURES.md](GESTURES.md).
4. The settings window writes changes through `Settings`, and the engine reloads its configuration (`-[Gesture reload]`). The engine also reloads on wake and on `SIGHUP`.

The app is a regular app while the settings window is open, so it appears in the Dock, and switches to a menu-bar-only accessory app when the window closes.

## Build and identities

`make build` builds the Debug app, `make release` the Release app, and `make dist` packages the Release app into a DMG with `appdmg` (npm). Debug builds are named `Jitouch Debug.app` and use the bundle ID `app.jitouch.Jitouch.debug`, so they never share permissions or settings with a release. Signing for development is described in the [README](../README.md#code-signing-for-development), and the signing identities in [ADR 0001](adr/0001-code-signing-identities.md).

`SystemEvents.h` is a generated Scripting Bridge header for the System Events app. Nothing uses it at the moment.
