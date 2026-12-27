import SwiftUI
import DictidyCore

struct CompatibleServerSettings: View {
    @Bindable var settings: SettingsStore
    @State private var address = ""
    @State private var token = ""
    @State private var models: [String] = []
    @State private var message: String?
    @State private var loadingModels = false

    private var savedAddress: String { settings.compatibleServer?.baseURL.absoluteString ?? "" }

    private var isSavedAddress: Bool {
        guard let server = settings.compatibleServer else { return false }
        return (try? CompatibleServerConfiguration(address: address).baseURL) == server.baseURL
    }

    var body: some View {
        Group {
            TextField("Server URL", text: $address, prompt: Text("http://192.168.1.10:11434/v1"))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onChange(of: address) { _, _ in
                    if !isSavedAddress { token = "" }
                    models = []
                }
                .onAppear(perform: loadSavedServer)
            SecureField("Bearer token (optional)", text: $token)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Save server", action: save)
                .buttonStyle(.borderless)
                .disabled(address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || loadingModels)
            if let server = settings.compatibleServer, isSavedAddress {
                TextField("Model ID", text: $settings.modelID)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !models.isEmpty {
                    Menu("Choose model") {
                        ForEach(models, id: \.self) { model in
                            Button(model) { settings.modelID = model }
                        }
                    }
                }
                Button(loadingModels ? "Loading models…" : "Load models") {
                    Task { await loadModels(from: server) }
                }
                .buttonStyle(.borderless)
                .disabled(loadingModels)
            }
            if let message {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func loadSavedServer() {
        address = savedAddress
        guard let server = settings.compatibleServer else { return }
        do { token = try CredentialStore.loadCompatibleToken(for: server) }
        catch { message = error.localizedDescription }
    }

    private func save() {
        do {
            try settings.saveCompatibleServer(address: address, token: token)
            address = savedAddress
            message = "Server saved."
        } catch {
            message = error.localizedDescription
        }
    }

    private func loadModels(from server: CompatibleServerConfiguration) async {
        loadingModels = true
        message = nil
        models = []
        defer { loadingModels = false }
        do {
            let token = try CredentialStore.loadCompatibleToken(for: server)
            let client = CompatibleServerClient(configuration: server, token: token) {
                try await CompatibleServerHTTP.session.data(for: $0)
            }
            let discovered = try await client.listModelIDs()
            guard settings.provider == .compatible, isSavedAddress, settings.compatibleServer == server else { return }
            settings.recordModels(discovered.map {
                RewriteModel(provider: .compatible, modelID: $0, displayName: $0, connectionID: server.id.uuidString)
            }, provider: .compatible)
            models = discovered
            if discovered.isEmpty { message = "No models found. Enter a model ID manually." }
        } catch {
            if isSavedAddress, settings.compatibleServer == server { message = error.localizedDescription }
        }
    }
}
