import SwiftUI

struct SettingsView: View {
    @Bindable var settings: SettingsStore
    @State private var key = ""
    @State private var message: String?
    @State private var keyLoaded = false

    var body: some View {
        Form {
            Section("Rewrite provider") {
                Picker("Provider", selection: $settings.provider) {
                    ForEach(RewriteProvider.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                if settings.provider == .chatgpt {
                    ChatGPTConnectionView(settings: settings)
                } else if settings.provider == .compatible {
                    CompatibleServerSettings(settings: settings)
                } else {
                    SecureField("API key", text: $key)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("apiKey")
                    Button("Save key") {
                        do {
                            try CredentialStore.save(key, provider: settings.provider)
                            message = key.isEmpty ? "Key removed." : "Key saved in Keychain."
                        } catch { message = error.localizedDescription }
                    }.disabled(!keyLoaded)
                    TextField("Model ID from your provider", text: $settings.modelID)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    Text("Use a text model available in your API account. API usage is billed separately from ChatGPT subscriptions.")
                        .font(.caption)
                }
                if !settings.reasoningEffortOptions.isEmpty {
                    Picker("Reasoning effort", selection: $settings.reasoningEffort) {
                        Text("Model default").tag(nil as ReasoningEffort?)
                        ForEach(settings.reasoningEffortOptions, id: \.self) { effort in
                            Text(effort.label).tag(Optional(effort))
                        }
                    }
                }
                if let message { Text(message).font(.caption) }
            }
            Section {
                Toggle("Rewrite automatically on opening", isOn: $settings.autoRewrite)
                Text("Opening Translate sends the selection to your provider and runs your default writing style.")
                    .font(.caption)
            } header: { Text("Seamless rewriting") }
            Section("Writing styles") {
                ForEach($settings.instructions) { $style in
                    NavigationLink {
                        Form {
                            TextField("Name", text: $style.name)
                            TextEditor(text: $style.systemPrompt).frame(minHeight: 260)
                                .accessibilityLabel("Style instructions")
                            Button("Use as default") { settings.selectedID = style.id }
                        }.navigationTitle("Edit style")
                    } label: {
                        HStack {
                            Text(style.name)
                            Spacer()
                            if settings.selectedID == style.id { Image(systemName: "checkmark") }
                        }
                    }
                }
                .onDelete { offsets in
                    settings.instructions.remove(atOffsets: offsets)
                    if !settings.instructions.contains(where: { $0.id == settings.selectedID }) {
                        settings.selectedID = settings.instructions.first?.id
                    }
                }
                Button("Add style") {
                    settings.instructions.append(Instruction(name: "New style", systemPrompt: "Improve clarity while preserving meaning."))
                }
                NavigationLink("Shared rewrite rules") {
                    TextEditor(text: $settings.basePrompt).padding().navigationTitle("Shared rules")
                }
            }
            #if DEBUG && targetEnvironment(simulator)
            Section("Simulator testing") {
                SimulatorFixtureToggle()
                Text("Returns a fixed test string without sending text or using credentials. Available only in simulator Debug builds.")
                    .font(.caption)
            }
            #endif
        }
        .navigationTitle("Settings")
        .task(id: settings.provider) {
            keyLoaded = false
            key = ""
            message = nil
            guard RewriteProvider.apiKeyProviders.contains(settings.provider) else { return }
            do {
                key = try CredentialStore.load(settings.provider)
                keyLoaded = true
            } catch { message = error.localizedDescription }
        }
    }
}

#if DEBUG && targetEnvironment(simulator)
private struct SimulatorFixtureToggle: View {
    @AppStorage("simulatorFixture", store: UserDefaults(suiteName: SettingsStore.group)) private var enabled = false
    var body: some View { Toggle("Use simulator test response", isOn: $enabled) }
}
#endif
