# Dictidy iOS implementation

For monorepo structure, shared core rules, and code style, see the root [AGENTS.md](../../AGENTS.md).

## Scope

Build Dictidy's rewriting experience for iPhone under `Apps/iOS/`, consuming the shared local Swift package at `Packages/DictidyCore/`. Translate is the primary integration, with optional automatic rewriting. No dictation, microphone permissions, clipboard monitoring, history, or backend.

## Architecture

- SwiftUI containing app (`App/`): rewrite scratchpad, setup guidance behind the Help button, provider credentials, editable base prompt, and writing styles. Model IDs can be discovered via Load models or entered manually.
- The iOS app icon is rendered edge-to-edge from `Apps/macOS/Resources/AppIcon.svg` so iOS applies the corner mask.
- ExtensionKit `TranslationUIProvider` extension (`Extension/`), iOS 18.4+. Uses `EXAppExtensionAttributes` with `com.apple.public.translation-ui-provider` (not an `NSExtension` action extension).
- Both targets compile `Shared/` and link the local `DictidyCore` package via `project.yml`. Settings use `group.com.bshkatrin.dictidy.ios` `UserDefaults`; Keychain uses `$(AppIdentifierPrefix)com.bshkatrin.dictidy.ios.shared`. Never save credentials in preferences.
- The app needs `com.apple.developer.translation-app` and the translation provider network access `Info.plist` flag. Both targets need the App Group and shared Keychain entitlements.
- Default Translation is chosen by the user in iOS Settings. Never use private APIs or silent default changes.
- The extension receives `context.inputText`, displays a reviewable rewrite, and calls `context.finish(translation:)` only on explicit Replace when `allowsReplacement` is true.
- Requests snapshot the style, provider, model, and credential. Source or style changes invalidate output; cancellation and stale responses must never replace a new selection with an old result.
- ChatGPT subscription sign-in uses `SFSafariViewController` and an ephemeral `NWListener` bound to `127.0.0.1` while keeping the containing app active. Retain the exact loopback redirect URI for code exchange; never substitute a custom URL scheme. Validate state, nonce, JWKS signature, issuer, audience, and subject.
- Each iPhone owns a persistent opaque host ID (never reuse Mac or Codex credentials). Account tokens live in one shared Keychain vault; file locking across app and extension serializes refresh rotation, and every use reloads from Keychain with no process-local token cache.
- Local/custom servers store the validated base URL in shared preferences and the optional server-bound bearer token in Keychain. Changing the base URL clears the model selection. Never attach cloud credentials or follow HTTP redirects. ATS allows local networking in both targets.
- Reasoning effort is stored per provider and model. Model default omits the field. OpenAI and ChatGPT plan send `reasoning.effort`; Anthropic sends `output_config.effort` with adaptive thinking on supported models.
- On iOS 26+, `AppleIntelligenceService` wraps `FoundationModels` behind `#if canImport(FoundationModels)` and `#available`. Guard iOS 27 `LanguageModelError` behind `#if compiler(>=6.4)` so CI builds cleanly on Xcode 26 SDKs.
- Automatic rewriting applies only inside the Translate extension when explicitly opted in, never during scratchpad typing.

## Build, test, and signing

Install Xcode and XcodeGen (`brew install xcodegen`), then run from `Apps/iOS/`:

```sh
xcodegen generate
swift test --package-path ../../Packages/DictidyCore
xcodebuild -project Dictidy.xcodeproj -scheme Dictidy -sdk iphonesimulator -configuration Debug CODE_SIGN_IDENTITY=- build
./Scripts/check.sh
```

- Simulator builds must be ad-hoc signed (`CODE_SIGN_IDENTITY=-`) so simulated entitlements are embedded. `CODE_SIGNING_ALLOWED=NO` compiles but cannot verify shared Keychain or translation eligibility.
- Simulator test fixtures must stay `DEBUG`-only and explicitly toggled. Do not claim live provider or subscription success without configured credentials.
- Physical-device installation requires a paid Apple Developer Program team that supports **Default Translation App** and the shared App Group. Apple's free Personal Team fails provisioning for Default Translation App; never remove that entitlement or App Group to mask the error.
- On a physical device, select the eligible team for both `Dictidy` and `DictidyTranslation`, enable the App Group on both bundle IDs, open the generated `Dictidy.xcodeproj`, and run (`Cmd-R`).
