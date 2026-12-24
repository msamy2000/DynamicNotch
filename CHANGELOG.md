# Changelog

All notable changes to DynamicNotch are documented in this file.

## [0.1.0] - 2026-12-24

### Added
- Native Swift 6 / SwiftUI / AppKit Dynamic Island for MacBook notched displays (`LSUIElement = true`).
- Alcove-style `NotchShape` with concave top-corner shoulders pinned flush to the top edge via `NotchPanel`.
- Menu-bar click-through (`NotchHostingView.hitTest(_:)`) and native right-click context menu.
- Global `⌘⇧,` hotkey via Carbon `RegisterEventHotKey` (no Accessibility permission required).
- `HoverIntentEngine` with velocity gating, dwell timer, collapse hysteresis, and two-finger swipe gestures.
- `ActivityPriorityEngine` with Focus Quiet Mode and deterministic priority stack.
- `TimerService` with Pomodoro presets, optional `shortcuts run` Focus sync, and 1.5pt peripheral progress hairline.
- `NowPlayingService` and `FullscreenMonitor` auto-hide.
- Companion Antigravity (`agy-plugin/dynamic-notch/`) lifecycle hook plugin with atomic state updates and `Focus AGY` action.
- Unit test suite (`swift test`) covering priority engine, geometry, hover intent, timer, and AGY service.
