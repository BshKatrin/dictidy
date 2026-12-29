# Dictidy

[![CI](https://github.com/BshKatrin/dictidy/actions/workflows/ci.yml/badge.svg)](https://github.com/BshKatrin/dictidy/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/BshKatrin/dictidy?display_name=tag&sort=semver)](https://github.com/BshKatrin/dictidy/releases/latest)
[![Platform](https://img.shields.io/badge/platform-macOS%2013.3%2B%20%7C%20iOS%2018.4%2B-blue)](#platforms-and-providers)
[![License](https://img.shields.io/badge/license-MIT-green)](LICENSE)

Personal fork of the MIT-licensed [Dictidy](https://github.com/danb235/dictidy), organized as a Swift monorepo for macOS and iOS with one shared core package.

- **macOS (`Apps/macOS`):** Menu-bar app for in-place text rewriting (global hotkey) and local on-device Whisper voice dictation.
- **iOS (`Apps/iOS`):** iPhone app and ExtensionKit Default Translation provider for rewriting selected text in place through the system **Translate** menu. See [Apps/iOS/README.md](Apps/iOS/README.md).
- **Shared core (`Packages/DictidyCore`):** Pure SwiftPM library containing models, prompts, provider clients, ChatGPT OAuth, reasoning effort, and diff logic used by both apps.

## Platforms and providers

| Capability | macOS (`Apps/macOS`) | iOS (`Apps/iOS`) |
| --- | --- | --- |
| Minimum OS | macOS 13.3+ (Apple Silicon) | iOS 18.4+ |
| Text integration | Global hotkey (synthetic Cmd+C / Cmd+V) | System Translate selection menu (explicit Replace) |
| Local Whisper dictation | Yes (`whisper.cpp` `large-v3-turbo`) | No |
| Anthropic & OpenAI API keys | Yes | Yes |
| ChatGPT plan OAuth | Yes | Yes |
| Apple Intelligence (on-device) | macOS 26+ | iOS 26+ |
| Apple Shortcuts | Yes | No |
| Local / custom OpenAI-compatible server | Core only | Yes |
| Reasoning effort picker | Core only | Yes |
| Local history | Yes (last 100 entries) | No (in-session diff only) |

## Project layout

```text
Packages/
  DictidyCore/           Shared SwiftPM library (.macOS 13.3+, .iOS 18.4+) + XCTests
Apps/
  macOS/
    Package.swift        CLT-buildable SwiftPM manifest (depends on local DictidyCore)
    Sources/Dictidy/     Menu-bar app, SwiftUI settings, permissions, Whisper, Shortcuts
    Sources/DictidyTests/ Dependency-free CLT test runner
    Tests/               Native macOS ChatGPT platform tests
    Scripts/             build-app.sh, run.sh, setup-signing.sh, test-chatgpt-platform.sh, uninstall.sh
    Resources/           Info.plist, AppIcon.svg, AppIcon.icns
  iOS/
    project.yml          XcodeGen spec (depends on local DictidyCore)
    App/                 iPhone SwiftUI host app
    Extension/           ExtensionKit TranslationUIProvider extension
    Shared/              iOS app + extension shared adapters (Keychain, App Group, RewritePanel)
    Tests/               iOS simulator XCTest suite
    Scripts/check.sh     Regenerate Xcode project + run core and simulator tests
docs/
  CHATGPT_TESTING.md     Manual acceptance checklist for ChatGPT subscription OAuth
```

## Build and run

### macOS (Command Line Tools only)

Requires Apple Silicon, macOS 13.3+, and Xcode Command Line Tools (`xcode-select --install`). Full Xcode is not required.

```sh
cd Apps/macOS
./Scripts/setup-signing.sh   # once: local self-signed identity so macOS grants persist across rebuilds
./Scripts/build-app.sh       # compiles and assembles Apps/macOS/Dictidy.app
./Scripts/run.sh             # launches it
```

To install into `/Applications`, quit Dictidy and copy the bundle:

```sh
ditto Apps/macOS/Dictidy.app /Applications/Dictidy.app
open /Applications/Dictidy.app
```

To target a specific SDK explicitly, prefix the build with `SDKROOT=/path/to/MacOSX.sdk`. Source builds stamp the latest changelog version with `-local` and check for updates in `BshKatrin/dictidy`.

To uninstall the macOS app and reset all local preferences, Keychain items, and TCC grants:

```sh
./Apps/macOS/Scripts/uninstall.sh --dry-run
./Apps/macOS/Scripts/uninstall.sh
```

### iOS (Xcode + XcodeGen)

Requires full Xcode (iOS 18.4+ SDK) and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
cd Apps/iOS
xcodegen generate
open Dictidy.xcodeproj
```

Installing the Translate integration on a physical iPhone requires a paid Apple Developer Program team (Apple's free Personal Team cannot provision the Default Translation App capability). See [Apps/iOS/README.md](Apps/iOS/README.md) and [Apps/iOS/AGENTS.md](Apps/iOS/AGENTS.md) for signing and setup details.

## Tests

```sh
# macOS (CLT-only): core tests + native ChatGPT loopback/Security checks
cd Apps/macOS
swift run DictidyTests
./Scripts/test-chatgpt-platform.sh

# Full Xcode: DictidyCore XCTests + iOS simulator suite
swift test --package-path Packages/DictidyCore
./Apps/iOS/Scripts/check.sh
```

CI ([.github/workflows/ci.yml](.github/workflows/ci.yml)) runs the macOS build, `DictidyTests` with a 99% line-coverage gate on `DictidyCore`, native macOS ChatGPT checks, `DictidyCore` XCTests, and iOS XcodeGen + simulator tests on every push and PR.

## Privacy and storage

- **Credentials:** API keys and ChatGPT OAuth tokens live in the macOS or iOS Keychain (never in `UserDefaults`, logs, or source control). Each credential is sent only to its fixed provider host.
- **Voice dictation (macOS):** Audio stays in memory and Whisper transcribes locally on-device. Dictate + Clean sends only the transcript to your selected rewrite provider.
- **Rewriting:** Apple Intelligence runs on-device. Cloud providers receive only the selected text and configured prompts (`store: false` on OpenAI). Local/custom servers send requests only to the URL you configure.
- **No telemetry:** Dictidy sends no analytics or tracking requests.

## Releasing

[.github/workflows/release.yml](.github/workflows/release.yml) publishes platform-specific GitHub Releases based on the pushed tag:

- **macOS (`vX.Y.Z` or `macos-vX.Y.Z`):** Update [CHANGELOG.md](CHANGELOG.md), push the tag, and CI builds, signs, zips, checksums, and publishes `Dictidy-vX.Y.Z.zip` / `Dictidy-macOS.zip`. Configure CI signing secrets once with `./Apps/macOS/Scripts/setup-ci-signing.sh`.
- **iOS (`ios-vX.Y.Z`):** Push the tag and CI archives the arm64 iOS app + Translation extension. With optional Ad Hoc signing secrets (`IOS_SIGNING_P12`, `IOS_SIGNING_PASSWORD`, `IOS_TEAM_ID`, `IOS_APP_PROVISIONING_PROFILE`, `IOS_EXTENSION_PROVISIONING_PROFILE`) it exports a signed `Dictidy-iOS-vX.Y.Z.ipa`; without them it publishes an unsigned `Dictidy-iOS-vX.Y.Z.xcarchive.zip` ready for Xcode Organizer Ad Hoc signing and export. iOS releases set `make_latest: false` so `/releases/latest` stays pointed at macOS for the macOS in-app updater.

## Documentation

- [ARCHITECTURE.md](ARCHITECTURE.md): System design, provider protocols, and build choices
- [AGENTS.md](AGENTS.md): Monorepo conventions and verification commands
- [Apps/iOS/README.md](Apps/iOS/README.md) & [Apps/iOS/AGENTS.md](Apps/iOS/AGENTS.md): iOS app usage, architecture, and signing
- [docs/CHATGPT_TESTING.md](docs/CHATGPT_TESTING.md): End-to-end ChatGPT OAuth acceptance checklist

## License

MIT, see [LICENSE](LICENSE).
