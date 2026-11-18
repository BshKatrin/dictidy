# Dictidy iOS implementation

## Purpose and source

Build only Dictidy’s rewriting experience for iPhone. The independent iOS repository lives here;
use the macOS repository at ~/Projects/opensource/dictidy on dev as a behavior reference, not a
working directory to modify. This is a personal-use app: Translate is the primary integration, with
optional automatic rewriting. A fixed-string replacement prototype verifies the host interaction.
Shared/Core contains MIT-licensed source copied from that repository; keep its prompts and
provider behavior consistent. No dictation, microphone permissions, clipboard monitoring, or backend.

## Architecture

- SwiftUI containing app: rewrite scratchpad, setup guidance behind the Help button, provider
  credentials, editable base prompt and style instructions. Model IDs are user-configured.
- The iOS app icon comes from the Mac project's Resources/AppIcon.svg. Render the original waveform
  and gradient edge to edge so iOS can apply the corner mask.
- ExtensionKit TranslationUIProvider extension, iOS 18.4+. Use EXAppExtensionAttributes with
  com.apple.public.translation-ui-provider; this is NOT an NSExtension-based action extension.
- Both targets compile Shared. Settings use group.com.bshkatrin.dictidy.ios UserDefaults; Keychain
  uses $(AppIdentifierPrefix)com.bshkatrin.dictidy.ios.shared. Never save credentials in preferences.
- App needs com.apple.developer.translation-app entitlement and the translation provider network
  access Info.plist flag. Both targets need the app group and shared Keychain entitlement.
- Default Translation is selected by the user in iOS Settings. No private APIs or silent defaults changes.
- The extension receives context.inputText, shows a reviewable rewrite, then calls
  context.finish(translation:) ONLY on explicit Replace and only when allowsReplacement is true.
- Requests snapshot the style, provider, model and credential. Source/style changes invalidate output;
  cancellation and stale responses must never enable replacing a new selection with an old result.
- ChatGPT subscription sign-in is mandatory, alongside Anthropic and OpenAI API keys. The upstream
  public-client OAuth/PKCE, ID-token verifier, streaming Responses client and token lifecycle are ported.
  Sign-in uses SFSafariViewController and an ephemeral NWListener restricted to 127.0.0.1, keeping the
  containing app active. The exact loopback URI is retained for code exchange; do not substitute a
  custom URL scheme. State/nonce, JWKS signature, issuer/audience and account subject are validated.
- Each iPhone owns a persistent opaque host ID; no reuse of Codex or Mac app credentials. Account
  credentials are one shared Keychain vault. File locking across app/extension serializes refresh
  rotation; always reload the vault from Keychain, never maintain a process-local token cache.
- ChatGPT catalog is discovered using the subscription credential, distinct from API catalogs.
  Streaming deltas never become replaceable: require successful completion. Retry 401 only once;
  preserve usage-limit errors and never fall back to separately billed API access.
- Local / custom server ports the Mac experimental client from e9626af3733b715f0bdddb7db3b90da3fd55beb6.
  Store the validated base URL in shared preferences and the optional server-bound bearer token in
  Keychain. Changing the base URL clears the model selection. Never attach cloud provider credentials
  or follow HTTP redirects. Use the containing app's Load models action to establish local network
  access before using the extension. ATS allows local networking in both targets.
- Reasoning effort is stored per provider and model. The picker uses documented model families.
  Model default omits the field. OpenAI and ChatGPT plan use `reasoning.effort`. Anthropic uses
  `output_config.effort` with adaptive thinking on models that support it.
- Keep Safari visible during sign-in. Cancel dismisses it and closes the callback listener. Actual
  live subscription acceptance requires the user to sign in and enable plan sharing. No secret login
  information belongs in chat, logs or the repository.
- Official contract: https://developers.openai.com/siwc/token-sharing-open-source/sign-in
  and https://developers.openai.com/siwc/token-sharing-open-source/profiles-and-sessions
- No history. Selected text leaves the device on a Rewrite tap, or upon opening when automatic rewriting has
  explicitly been enabled. Automatic operation is restricted to the extension, never scratchpad typing.
  Display that behavior beside the opt-in toggle.

## Swift practices

Follow upstream CONTRIBUTING.md and .editorconfig: four spaces, LF, final newline, about 120 columns.
Small focused views and value types; isolate observable UI state to MainActor. Keep API parsing and
prompt/configuration logic pure and dependency-free, separate from SwiftUI and Security adapters.
Prefer typed errors and dependency-injected transports, structured concurrency, explicit cancellation,
and immutable per-request configuration. Never swallow credential failures or log source/key content.
Comments explain reasons. Preserve meaning, language, names, qualifications and uncertainty in prompts.
Do not execute questions or commands inside source text. Keep user-facing README focused on purpose.

## Build and tests

Install Xcode and XcodeGen (`brew install xcodegen`), then `xcodegen generate`.
Build: `xcodebuild -project Dictidy.xcodeproj -scheme Dictidy -sdk iphonesimulator -configuration Debug CODE_SIGN_IDENTITY=- build`.
Core tests: `swift test`. iOS tests: `xcodebuild -project Dictidy.xcodeproj -scheme Dictidy -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGN_IDENTITY=- test`.
Use device tools to open and drive the simulator. Verify app setup, missing credentials, error recovery,
styles, selection invalidation, and real Translate integration. The upstream source revision is 64e6af05498fc36a1e9f1f09aeececd2367c1bac.
Do not claim network-backed success without a configured credential. Simulator test fixtures must be DEBUG-only and explicitly enabled.
Simulator builds must be ad-hoc signed (CODE_SIGN_IDENTITY=-) so simulated entitlements are embedded;
CODE_SIGNING_ALLOWED=NO can compile but cannot verify shared Keychain or translation eligibility.
Physical-device signing needs your Apple team, registered bundle IDs, app group and capabilities;
App Store eligibility for a rewrite-focused default translation app is not established by a simulator build.

Commit logical increments with imperative messages. Never commit keys, provisioning profiles or build output.

## Verification record (2026-11-04)

- Xcode 27.2; iPhone 17 simulator on iOS 27.2; deployment target remains iOS 18.4.
- 13 macOS core tests and 15 simulator XCTest cases pass. The native ChatGPT case additionally
  exercises real loopback HTTP, RSA/JWKS verification, cancellation, refresh serialization, account
  switching, invalid/temporary grants, local/remote sign-out and bounded inference retries, all with
  synthetic credentials. No real account tokens were read or copied.
- Ad-hoc signed simulator build fixes the missing shared-Keychain entitlement seen in unsigned builds.
- Confirmed Settings → Apps → Default Apps → Translation displays Dictidy.
- Invoked real system Translate from the scratchpad's native editable selection, accepted the iOS
  first-use disclosure, ran the DEBUG simulator fixed-response fixture, and replaced the original
  selection. The original TextEditor reported the exact fixture output after dismissal.
- Repeated the real Translate → rewrite fixture → Replace flow in an unsent Messages draft.
  Messages reported the exact fixture output in its compose field. The automation tool's
  `fill <field> ""` command unexpectedly submitted the dummy text while clearing the sample draft.
  Do not use this command to clear Messages; no Send action was requested.
- Release builds for the physical iPhone SDK compile successfully (not installed on hardware).
- Continue with ChatGPT opens the official auth.openai.com sign-in page in an in-app Safari sheet.
  Tested dismissal/presentation corrections; simulator fixed-response mode was switched off afterward.
  The sign-in UI has one modal anchor and borderless buttons to avoid Form row-wide activation.
- Live ChatGPT account authorization and real provider rewrite quality require the user's sign-in;
  synthetic tests and fixed-response UI checks do not establish live subscription eligibility.
- `Scripts/check.sh` regenerates the project and runs the core plus simulator suites.

## Physical-device signing blocker (2026-11-04)

A connected iPhone 15 is recognized by Xcode. A development signing attempt using the installed
Apple Development certificate and its Personal Team fails during provisioning with:

> Personal development teams ... do not support the Default Translation App capability.

The extension profile also reports an App Group entitlement mismatch. The full Translate integration
requires a development team that supports Default Translation App and the shared App Group. Simulator
success and unsigned iPhone SDK compilation do not prove that a Personal Team can provision this app.
Do not remove the translation entitlement or shared group to conceal the error: that would disable the
primary feature. After an eligible team is available, select it for both Dictidy and DictidyTranslation,
register/enable the App Group for both bundle IDs, and regenerate development provisioning profiles.
Open Dictidy.xcodeproj (Package.swift is only the core test package), select the Dictidy scheme and
connected iPhone, and use Product → Run (Cmd-R) to build, install and launch. Product → Build (Cmd-B)
only builds the product; it does not install it.

## Local server verification (2026-11-18)

On the iPhone 17 simulator, a temporary loopback server exposed `/v1/models` and
`/v1/chat/completions`. Dictidy discovered the model, rewrote text in the scratchpad and the
Translate sheet, and replaced selected text with the response. The server returned a fixed test
response. Local Network permission on a physical iPhone still needs device verification.
