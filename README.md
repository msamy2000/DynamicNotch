# DynamicNotch

A minimalist, native macOS Swift 6 / SwiftUI / AppKit Dynamic Island for your MacBook's physical notch—inspired by [Alcove](https://tryalcove.com), with zero Dock or Menu Bar clutter and deep-focus ergonomics.

## Features

- **Hardware-Fused Notch UI**: Pure `#000000` OLED-style `NotchShape` with concave top-corner shoulders that blend flush into the physical MacBook notch.
- **Completely Invisible Agent**: Runs as `LSUIElement = true` (no Dock icon, no Menu Bar icon). Open Settings via **right-click on the notch** or the global shortcut **`⌘⇧,`**.
- **Hover-Intent & Velocity Gating**: Ignores fast cursor passes toward the menu bar; expands smoothly only on intentional dwell, with generous collapse hysteresis and two-finger trackpad swipe gestures.
- **Menu-Bar Click-Through**: Custom `NotchHostingView.hitTest(_:)` passes clicks outside the active notch shape straight through to the menu bar.
- **Deterministic Activity Priority Stack**: Smooth, jitter-free handoffs across:
  1. `agyUrgent` (Antigravity needs input / error)
  2. `transientHUD` (system HUDs)
  3. `timer` (live Focus / Pomodoro countdown)
  4. `nowPlaying` (active media playback)
  5. `agyActive` (Antigravity working)
  6. `idle`
- **Live Timer / Pomodoro + Deep-Work Focus Sync**:
  - 1.5pt **peripheral progress hairline** hugging the bottom edge of the notch.
  - **Quiet Mode** suppresses non-urgent activities during Focus timers while letting urgent Antigravity alerts through.
  - Optional macOS Shortcuts (`shortcuts run`) integration to toggle Focus/DND.
- **Full-Screen Auto-Hide**: Automatically tucks away during native macOS full-screen apps.
- **Companion Antigravity (AGY) Plugin**: Zero-polling lifecycle hook (`agy-plugin/dynamic-notch/`) that pushes `PreInvocation`, `PreToolUse` (`ask_question`), `PostToolUse`, and `Stop` events atomically to `~/Library/Application Support/DynamicNotch/agy-state.json`.

## Requirements

- macOS 15.0+ (tested on macOS 27.3, Apple Silicon M4 MacBook)
- Swift 6+ Command Line Tools (no Xcode.app required)

## Build & Run

```bash
# Build, bundle, and ad-hoc sign build/DynamicNotch.app
./scripts/bundle.sh

# Run the app
open build/DynamicNotch.app
```

### Run Tests

```bash
swift test
```

## Antigravity (AGY) Plugin Setup

Copy the bundled plugin into your global Antigravity plugins directory:

```bash
mkdir -p ~/.gemini/config/plugins
cp -r agy-plugin/dynamic-notch ~/.gemini/config/plugins/dynamic-notch
```

Once installed, the notch will automatically show:
- **AGY / Working** while a turn is running
- **AGY! / Input** when Antigravity needs your input or hits an error
- Click **Focus AGY** in the expanded notch to jump straight back to Antigravity.

## Architecture

```
Sources/DynamicNotch/
├── App/          # AppDelegate, DynamicNotchApp, NotchWindowController (NotchPanel & NotchHostingView)
├── Core/         # ActivityPriorityEngine, HoverIntent, NotchGeometry, SettingsStore
├── Services/     # AntigravityService, FullscreenMonitor, GlobalHotkey, NowPlayingService, TimerService
└── UI/           # NotchRootView (with NotchShape), SettingsView
agy-plugin/
└── dynamic-notch/ # Antigravity plugin (plugin.json, hooks.json, scripts/notify_notch.py)
Tests/
└── DynamicNotchTests/ # Unit tests for priority engine, geometry, hover-intent, timer, and AGY service
```

## License

MIT — see [LICENSE](LICENSE).
