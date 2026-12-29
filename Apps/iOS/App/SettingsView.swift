import SwiftUI
import DictidyCore

struct SettingsView: View {
    @Bindable var settings: SettingsStore
    @State private var key = ""
    @State private var message: String?
    @State private var keyLoaded = false
    @State private var models: [RewriteModel] = []
    @State private var loadingModels = false

    var body: some View {
        Form {
            Section("Rewrite provider") {
                Picker("Provider", selection: $settings.provider) {
                    ForEach(RewriteProvider.supportedOnCurrentPlatform, id: \.self) { Text($0.displayName).tag($0) }
                }
                if settings.provider == .chatgpt {
                    ChatGPTConnectionView(settings: settings)
                } else if settings.provider == .appleIntelligence {
                    AppleIntelligenceSettings()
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
                    if !models.isEmpty {
                        Menu("Choose model") {
                            ForEach(models) { model in
                                Button(model.displayName) { settings.modelID = model.modelID }
                            }
                        }
                    }
                    Button(loadingModels ? "Loading models…" : "Load models") {
                        Task { await loadModels() }
                    }.disabled(!keyLoaded || loadingModels)
                    if let url = settings.provider.keyURL { Link("Get API key", destination: url) }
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
                            Picker("Model", selection: $style.modelOverrideID) {
                                Text("Use default").tag(nil as String?)
                                if let id = style.modelOverrideID, !settings.styleModels.contains(where: { $0.id == id }) {
                                    Text(id).tag(Optional(id))
                                }
                                ForEach(settings.styleModels) { model in
                                    Text(model.label).tag(Optional(model.id))
                                }
                            }
                            Text("Uses this model and connection. Load models in Rewrite provider to see more choices. An unavailable connection produces an error; it never falls back to another provider.")
                                .font(.caption)
                            TextEditor(text: $style.systemPrompt).frame(minHeight: 260)
                                .accessibilityLabel("Style instructions")
                            Button(settings.selectedID == style.id ? "Default style" : "Use as default") {
                                settings.selectedID = style.id
                            }
                            .disabled(settings.selectedID == style.id)
                            Button("Duplicate style") { settings.instructions.append(style.duplicated()) }
                        }.navigationTitle("Edit style")
                    } label: {
                        HStack {
                            Text(style.name)
                            Spacer()
                            if settings.selectedID == style.id { Image(systemName: "checkmark") }
                        }
                    }
                }
                .onMove { settings.instructions.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { offsets in
                    settings.instructions.remove(atOffsets: offsets)
                    if !settings.instructions.contains(where: { $0.id == settings.selectedID }) {
                        settings.selectedID = settings.instructions.first?.id
                    }
                }
                Button("Add style") { settings.addStyle() }
                NavigationLink("Shared rewrite rules") {
                    Form {
                        TextEditor(text: $settings.basePrompt).frame(minHeight: 300)
                            .accessibilityLabel("Shared rewrite rules")
                        Button("Reset to default") { settings.basePrompt = Instruction.baseSystemPromptDefault }
                            .disabled(settings.basePrompt == Instruction.baseSystemPromptDefault)
                    }.navigationTitle("Shared rules")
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
        .toolbar { EditButton() }
        .buttonStyle(.borderless)
        .task(id: settings.provider) {
            models = []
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

    @MainActor private func loadModels() async {
        let provider = settings.provider
        loadingModels = true
        message = nil
        defer { loadingModels = false }
        do {
            let savedKey = try CredentialStore.load(provider)
            guard !savedKey.isEmpty else { throw RewriteFailure.setup }
            let discovered: [RewriteModel]
            switch provider {
            case .anthropic:
                discovered = try await AnthropicClient(apiKey: savedKey).listModels().sortedByDisplayName().map {
                    RewriteModel(provider: .anthropic, modelID: $0.id, displayName: $0.displayName)
                }
            case .openai:
                discovered = try await OpenAIClient(apiKey: savedKey).listModels()
            default: return
            }
            guard settings.provider == provider else { return }
            settings.recordModels(discovered, provider: provider)
            models = discovered
            message = discovered.isEmpty ? "No models found. Enter a model ID manually." : nil
        } catch {
            if settings.provider == provider { message = error.localizedDescription }
        }
    }

}

#if DEBUG && targetEnvironment(simulator)
private struct SimulatorFixtureToggle: View {
    @AppStorage("simulatorFixture", store: UserDefaults(suiteName: SettingsStore.group)) private var enabled = false
    var body: some View { Toggle("Use simulator test response", isOn: $enabled) }
}
#endif
