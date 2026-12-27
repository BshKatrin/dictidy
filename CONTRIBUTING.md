# Contributing to Dictidy

Thanks for your interest! Dictidy is a small, focused macOS menu-bar app. Bug reports, docs fixes,
and well-scoped features are all welcome. New here? Issues labeled **`good first issue`** are the
ideal place to start.

## Prerequisites

- **macOS app:** macOS 13.3+ on Apple Silicon and **Xcode Command Line Tools** (`xcode-select --install`).
  **Full Xcode is not required** for macOS; it builds with `swift build` inside `Apps/macOS` (see
  [`ARCHITECTURE.md`](ARCHITECTURE.md) for why `KeyboardShortcuts` is pinned and why whisper ships
  as a prebuilt XCFramework).
- **iOS app:** Full Xcode (iOS 18.4+ SDK) and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

## Build & run (macOS)

```sh
cd Apps/macOS
./Scripts/setup-signing.sh   # once: a local self-signed cert so macOS permissions persist across rebuilds
./Scripts/build-app.sh       # compiles + assembles Dictidy.app (downloads deps on first run)
./Scripts/run.sh             # launches it
```

See the README's [Build from source](README.md#build-from-source) section for the full walkthrough
and signing explanation (macOS ties Accessibility/Keychain grants to the code signature).

## Tests & coverage

```sh
# macOS (CLT-only)
cd Apps/macOS
swift run DictidyTests
./Scripts/test-chatgpt-platform.sh

# Shared core XCTests + iOS simulator suite (requires full Xcode + XcodeGen)
swift test --package-path Packages/DictidyCore
./Apps/iOS/Scripts/check.sh
```

Pure logic shared by macOS and iOS lives in **`Packages/DictidyCore`** and is unit-tested by both the
dependency-free runner in `Apps/macOS/Sources/DictidyTests/` (XCTest isn't usable under CLT-only) and
`Packages/DictidyCore/Tests/DictidyCoreTests/`. **CI enforces a coverage floor on `DictidyCore`**
(currently 99% lines). New pure logic belongs in `DictidyCore` with tests; keep it covered.
The ChatGPT platform checks in `Apps/macOS/Tests/ChatGPTPlatformTests.swift` exercise the native
callback listener, identity signatures, and token renewal with synthetic credentials and an in-memory
vault. They do not access your saved account. See [the acceptance checklist](docs/CHATGPT_TESTING.md)
for manual subscription testing.

## Code layout

- **`Packages/DictidyCore`**: pure, dependency-free logic shared by both apps (models, prompts, API
  parsing, provider selection, reasoning effort, diffing).
- **`Apps/macOS`**: the macOS menu-bar app (SwiftUI views, permissions, hotkeys, Whisper dictation,
  Apple Shortcuts, and rewrite orchestration).
- **`Apps/iOS`**: the iPhone host app and ExtensionKit `TranslationUIProvider` extension.

## Code style

- Follow [`.editorconfig`](.editorconfig): spaces, 4-space Swift indent, LF, final newline, no trailing
  whitespace, ~120-col lines.
- Otherwise, **match the surrounding style**. The codebase is consistently hand-formatted. Keep comments
  explaining *why*, not *what*.

## Pull requests

1. Branch from `main`; keep PRs **small** and focused on one thing.
2. `swift run DictidyTests` passes and CI is green.
3. Update [`CHANGELOG.md`](CHANGELOG.md) under `## [Unreleased]` for any user-facing change.
4. We keep a **linear history**: rebase onto `main` rather than merging `main` into your branch.
5. Write clear, imperative commit messages ("Add X", "Fix Y"), one logical change each.

## Reporting bugs & requesting features

Open a [GitHub issue](https://github.com/danb235/dictidy/issues). For bugs, include your macOS version,
what you did, what you expected, and what happened (steps to reproduce help a lot). For feature
requests, describe the use case first, then the idea. Search open issues before filing to avoid
duplicates. Looking for somewhere to jump in? Browse the **`good first issue`** label.

## Releasing

Maintainers only, see the README's [Releasing](README.md#releasing) section.
