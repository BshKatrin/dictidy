# Dictidy monorepo guide

## Layout

- `Packages/DictidyCore/`: Shared pure SwiftPM library (`.macOS("13.3")`, `.iOS("18.4")`, `swift-tools-version: 5.9`). Single source of truth for models, prompts, provider clients, OAuth, reasoning effort, diffing, and shared XCTests.
- `Apps/macOS/`: macOS menu-bar app (`MenuBarExtra`, `LSUIElement`, Whisper dictation, hotkeys, Apple Shortcuts, Accessibility capture/paste). Builds with Command Line Tools only (no full Xcode required).
- `Apps/iOS/`: iPhone host app and ExtensionKit `TranslationUIProvider` extension. Generated from `Apps/iOS/project.yml` via XcodeGen (`Dictidy.xcodeproj` is gitignored). See [Apps/iOS/AGENTS.md](Apps/iOS/AGENTS.md) for iOS-specific extension, signing, and simulator details.

## Shared core rules

- Put pure, dependency-free logic in `Packages/DictidyCore/Sources/DictidyCore/`. Never copy core files into `Apps/macOS` or `Apps/iOS`.
- Keep `DictidyCore` buildable under `swift-tools-version: 5.9` and `.macOS("13.3"), .iOS("18.4")`. Guard newer OS APIs with `@available` and `#if canImport(...)`.
- `RewriteProvider.allCases` includes all providers across platforms. Platform UI pickers and stores must use `RewriteProvider.supportedOnCurrentPlatform`.
- CI enforces a **99% line-coverage floor** on `Packages/DictidyCore/Sources/DictidyCore/*.swift` via the macOS `DictidyTests` runner. Add tests to `Apps/macOS/Sources/DictidyTests/` (CLT-compatible) and `Packages/DictidyCore/Tests/DictidyCoreTests/` (XCTest) whenever changing core logic.
- Never silently fall back from a disconnected subscription, on-device, shortcut, or custom server provider to a separately billed API key.

## Build and test commands

### macOS (Command Line Tools only)

```sh
cd Apps/macOS
swift build
swift run DictidyTests
./Scripts/test-chatgpt-platform.sh
./Scripts/build-app.sh          # assembles and signs Apps/macOS/Dictidy.app
```

If the active CLT `MacOSX.sdk` is a macOS 27 beta SDK where SwiftUI `@State` requires Xcode's macro plugin, pass an installed macOS 26 SDK explicitly:

```sh
SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift build --sdk "$SDKROOT"
```

Keep `KeyboardShortcuts` pinned to `1.15.0` and `whisper.cpp` as a prebuilt XCFramework binary target so CLT builds stay functional without full Xcode.

### Core XCTests and iOS (full Xcode + XcodeGen)

```sh
swift test --package-path Packages/DictidyCore
./Apps/iOS/Scripts/check.sh
```

`Apps/iOS/Scripts/check.sh` runs `xcodegen generate`, core `swift test`, and iOS simulator `xcodebuild test` with ad-hoc signing (`CODE_SIGN_IDENTITY=-`).

## Code style

- Follow `.editorconfig`: 4 spaces for Swift, LF, final newline, no trailing whitespace, ~120 columns.
- Write small focused views and value types. Isolate observable UI state to `@MainActor`.
- Prefer typed errors, injectable transports, structured concurrency, explicit cancellation, and immutable per-request snapshots.
- Never commit keys, tokens, provisioning profiles, `.xcodeproj` output, or build artifacts.
- Keep comments explaining why, not what. Commit logical increments with imperative messages.
