# Mac rewriting parity audit

Compared against `/Users/kat/Projects/opensource/dictidy` at
`64e6af05498fc36a1e9f1f09aeececd2367c1bac` on 2026-11-30. The Mac checkout was not modified.
Scope follows this repository's AGENTS.md: bring the rewriting experience to iPhone.

| Mac capability | iPhone equivalent / outcome |
| --- | --- |
| Rewrite selected text in another app | Existing system Translate extension, explicit Replace only |
| Anthropic and OpenAI API connections | Existing Keychain credentials and clients; added Load models and model menus |
| ChatGPT subscription, multiple accounts, sign-in/out, model discovery | Existing native OAuth, account selection, Keychain vault and streaming client |
| Provider-specific models and billing | Existing explicit provider selection; no automatic switch from plan to paid API |
| Named, editable custom instructions | Existing styles; added duplication and reordering |
| Model override per instruction | Added provider-qualified model selection per style; default remains optional |
| Editable shared base rules and reset | Existing editor; added Reset to default |
| Upgrade unedited legacy defaults | Added one-time upstream preset/base migration; preserve custom edits and deletions |
| Before/after word differences | Added Compare changes for the current result; bounded memory for long text |
| Copy generated text | Added Copy result; existing native text selection also supports copying |
| Rewrite again with another instruction | Existing style picker and Rewrite / Try again |
| Cancel, failure recovery, incomplete-response protection | Existing generation-checked session and provider validation |
| Per-instruction hotkeys, menu bar, accessibility paste and clipboard restoration | Replaced by iOS Translate selection and explicit replacement |
| Apple Intelligence (on-device `FoundationModels`) | Supported on iOS 26+ (provider and per-style override); degrades cleanly on older iOS or ineligible devices |
| Apple Shortcuts provider (`shortcuts run`) | macOS-only: iOS does not provide `/usr/bin/shortcuts` or background subprocess execution inside apps or Translate extensions |
| Launch at login, app updater, permissions for Mac automation | Mac-only system integration |
| Whisper dictation, model downloads, audio controls, Dictate + Clean | Explicitly outside iOS scope |
| Persistent history, history deletion/undo, copy/paste last saved result | Explicitly outside iOS scope; current result remains available until invalidated |

The iOS app additionally supports a scratchpad, optional automatic rewriting in Translate,
local/custom servers, and per-provider/model reasoning effort.

## Implementation notes

Model catalogs store only model metadata in shared preferences. Manual model IDs remain supported.
Style overrides retain their own model when the default changes. ChatGPT overrides bind to the
selected account registration; local overrides bind to the saved server identity. Switching either
connection requires choosing a new override or Use default. Missing credentials surface an error;
requests do not fall back to another provider. Reasoning effort follows the override's provider/model.

Provider clients, shared prompts and OAuth core were compared with the Mac source. Existing iOS
client differences add reasoning effort, local-server support and stricter incomplete Anthropic response
validation. Prompt text and default style definitions remain identical to the reference.

## Verification

Core tests cover qualified model identities and exact before/after reconstruction, including the
long-passage comparison fallback. Simulator tests additionally cover preset migration, persistence,
catalog selection, account/server binding, cancellation, retries and synthetic ChatGPT lifecycle.
Verification on 2026-11-30: 17 core tests and 21 iPhone 17 simulator tests passed, with both app
and extension ad-hoc signed. A concurrent device-tool launch interrupted one additional simulator
run; rerunning the final suite without UI automation passed. Run `Scripts/check.sh` for both suites.

Simulator UI spot checks confirmed Settings, the style editor and its discovered-model menu.
The existing ChatGPT connection populated its catalog; no rewrite text was submitted for that check.

Live provider inference and subscription acceptance were not established by synthetic tests.
Physical-device installation still needs a team supporting Default Translation App and App Groups;
Local Network permission still needs verification on hardware. Historical host-Translate verification
and signing details remain in AGENTS.md.

## Default Translation acceptance (2026-11-30)

On the iPhone 17 simulator (iOS 27.2), confirmed Settings → Apps → Default Apps → Translation
shows Dictidy selected. From the scratchpad's native editable text selection, chose Select All →
Translate. iOS presented the Dictidy TranslationUIProvider sheet. With the DEBUG simulator fixture
explicitly enabled, tapped Rewrite, reviewed the result and tapped Replace selection. The sheet
closed and the host TextEditor reported exactly `This is a simulator test rewrite.` instead of the
original selection. This exercises the real system translation handoff and replacement, not a
scratchpad Rewrite button or mocked host context. The fixture was disabled afterward; automatic
rewriting stayed off. No live provider request was needed. No implementation changes were required.
