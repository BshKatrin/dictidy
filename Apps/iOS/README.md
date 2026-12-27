# Dictidy for iPhone

Turn rough thoughts into clear writing, wherever you write.

Dictidy brings the rewrite experience from the Mac to iPhone. Select text in an app, choose **Translate**, pick a writing style, then replace the selection with your improved text. No copy-and-paste round trip.

Choose **Auto Clean** to tidy dictated speech or **Rewrite** for a polished, natural message. You can also create your own styles. Duplicate a style to make a variation, or use **Edit** in Settings
to reorder and delete styles. Each style can use the default model or a model of its own, including
one from another provider. Use **Load models** in provider settings to populate those choices.
Shared rewrite rules apply to every style and can be reset to their defaults.

After a rewrite, **Compare changes** highlights removed and added words without saving a history.
Use **Copy result** to copy the finished text.

## Get started

Installing the Translate integration on your own iPhone requires an Apple Developer Program team;
Apple’s free Personal Team cannot provision its Default Translation App capability. App Store publication is not required.

Requires iOS 18.4 or later. Open Dictidy, choose a rewrite provider and model in Settings. Then choose Dictidy in **Settings → Apps → Default Apps → Translation**. Tap **Help** in Dictidy to see these steps again.

Select text in an editable field and tap **Translate** in the selection menu. Review the rewrite and tap **Replace selection**. In read-only text, you can review and copy the result instead. Availability depends on the source app supporting the system text-selection menu.

For supported OpenAI, ChatGPT plan, and Anthropic models, use **Reasoning effort** in Settings.
Dictidy remembers the choice for each provider and model. **Model default** lets the provider choose.

For a self-hosted model, pick **Local / custom server** and enter its OpenAI-compatible API base URL
(for example, `http://192.168.1.10:11434/v1`). Save the server with an optional bearer token, then
tap **Load models** or enter the model ID. For a server on your local network, use **Load models**
from Dictidy and allow Local Network access if iOS asks. Use an address your iPhone can reach.

On iPhones running iOS 26 or later with Apple Intelligence enabled, pick **Apple Intelligence** to
rewrite locally on-device with Apple’s Foundation Models — no account, API key, or network call
needed.

Text is sent when you tap Rewrite, or when the sheet opens if you enable automatic rewriting.
ChatGPT connections use your eligible subscription’s sharing allowance. API-key connections are billed by the provider. Credentials are stored in the iPhone Keychain. Dictidy does not keep a rewrite history or run its own server.

This app focuses on rewriting. It does not include the Mac app’s dictation engine.

Development and testing details are in [AGENTS.md](AGENTS.md) and the root [README.md](../../README.md). Based on the MIT-licensed [Dictidy](https://github.com/danb235/dictidy).
