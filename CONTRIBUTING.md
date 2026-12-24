# Contributing to DynamicNotch

Thanks for your interest in contributing!

## Getting Started

1. Fork the repository and create a branch for your change.
2. Ensure you have Swift 6+ Command Line Tools installed on macOS 15+.
3. Run the test suite:
   ```bash
   swift test
   ```
4. Build and verify the signed app bundle:
   ```bash
   ./scripts/bundle.sh && codesign --verify --deep --strict build/DynamicNotch.app
   ```

## Guidelines

- Keep the app lightweight and zero-bloat (`LSUIElement = true`, no Dock or Menu Bar icons).
- Prefer documented macOS APIs; avoid private-entitlement bypasses or SIP workarounds.
- Add unit tests in `Tests/DynamicNotchTests/` for changes to `Core/` or `Services/`.
- Keep `agy-plugin/dynamic-notch/scripts/notify_notch.py` resilient: it must always print `{}` to stdout and exit `0`.
