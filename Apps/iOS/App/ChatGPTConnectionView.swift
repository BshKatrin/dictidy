import SafariServices
import SwiftUI
import DictidyCore

struct ChatGPTConnectionView: View {
    @Bindable var settings: SettingsStore
    @StateObject private var service = ChatGPTSignInService()
    @State private var models: [RewriteModel] = []
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !service.accounts.isEmpty {
                Picker("ChatGPT account", selection: Binding(
                    get: { service.selectedAccountID ?? "" }, set: { service.selectAccount($0); models = [] })) {
                    ForEach(service.accounts) { Text($0.label).tag($0.id) }
                }.disabled(service.isBusy)
            }
            Button("Continue with ChatGPT") { service.signIn() }.disabled(service.isBusy)
            if !service.accounts.isEmpty {
                Button("Add another ChatGPT account") { service.signIn(addAccount: true) }.disabled(service.isBusy)
            }
            if service.isSigningIn {
                ProgressView("Waiting for ChatGPT sign-in…")
                Button("Cancel sign-in") { service.cancelSignIn() }
            }
            if service.isConnected {
                if !settings.modelID.isEmpty { Text("Selected model: " + settings.modelID).font(.caption) }
                Button("Refresh ChatGPT models") { Task { await refreshModels() } }.disabled(loading)
                if !models.isEmpty {
                    Picker("ChatGPT model", selection: $settings.modelID) {
                        Text("Choose a model").tag("")
                        ForEach(models) { Text($0.displayName).tag($0.modelID) }
                    }
                }
                Button("Disconnect ChatGPT", role: .destructive) { Task { await service.disconnect(); models = [] } }
            }
            Link("Manage ChatGPT usage", destination: ChatGPTSignInService.usageURL)
            Text("Uses your eligible ChatGPT subscription and its sharing limits. API credits are separate. Dictidy never switches to billed API access automatically.")
                .font(.caption)
            if let message = error ?? service.message { Text(message).font(.caption) }
        }
        .buttonStyle(.borderless)
        .sheet(item: $service.browserRequest) { request in
            SignInBrowser(url: request.url, cancel: service.cancelSignIn).ignoresSafeArea()
                .interactiveDismissDisabled()
        }
        .alert("ChatGPT plan connected", isPresented: $service.showPlanConfirmation) {
            Button("OK", role: .cancel) {}
        } message: { Text("Rewrites use your ChatGPT plan sharing allowance. You can manage or revoke access through Manage ChatGPT usage.") }
        .task { if service.isConnected { await refreshModels() } }
        .onChange(of: service.isConnected) { _, connected in
            if connected { Task { await refreshModels() } }
        }
        .onChange(of: service.selectedAccountID) { _, _ in settings.modelID = ""; models = [] }
    }

    private func refreshModels() async {
        guard let account = service.selectedAccountID else { return }
        loading = true
        error = nil
        defer { loading = false }
        do {
            let discovered = try await service.authorized(accountID: account) { token in
                try await ChatGPTClient(accessToken: token, connectionID: account,
                                        transport: { try await ChatGPTHTTP.session.data(for: $0) }).listModels()
            }
            guard service.selectedAccountID == account else { return }
            models = discovered
            settings.recordModels(discovered, provider: .chatgpt)
        } catch { self.error = error.localizedDescription }
    }
}

private struct SignInBrowser: UIViewControllerRepresentable {
    let url: URL
    let cancel: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(cancel: cancel) }
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
    final class Coordinator: NSObject, SFSafariViewControllerDelegate {
        let cancel: () -> Void
        init(cancel: @escaping () -> Void) { self.cancel = cancel }
        func safariViewControllerDidFinish(_ controller: SFSafariViewController) { cancel() }
    }
}
