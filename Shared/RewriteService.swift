import Foundation

enum RewriteFailure: LocalizedError {
    case setup, emptySource, tooLong
    var errorDescription: String? {
        switch self {
        case .setup: return "Open Dictidy → Settings, add an API key and model, and choose a writing style."
        case .emptySource: return "Select or enter some text first."
        case .tooLong: return "Please select a shorter passage (up to 30,000 characters)."
        }
    }
}

struct RewriteRequest {
    let text: String
    let prompt: String
    let provider: RewriteProvider
    let model: String
    let key: String
    let accountID: String?

    @MainActor init(text: String, settings: SettingsStore) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw RewriteFailure.emptySource }
        guard text.count <= 30_000 else { throw RewriteFailure.tooLong }
        guard let style = settings.selectedInstruction else { throw RewriteFailure.setup }
        let model = settings.modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = settings.provider == .chatgpt ? "" : try CredentialStore.load(settings.provider)
        let accountID = UserDefaults(suiteName: SettingsStore.group)!.string(forKey: "chatgpt.selectedAccount")
        guard !model.isEmpty else { throw RewriteFailure.setup }
        if settings.provider == .chatgpt {
            guard accountID != nil else { throw ChatGPTError.notConnected }
        } else if key.isEmpty { throw RewriteFailure.setup }
        self.accountID = accountID
        self.text = text
        self.prompt = Instruction.composeSystemPrompt(base: settings.basePrompt, style: style.systemPrompt)
        self.provider = settings.provider
        self.model = model
        self.key = key
    }

    @MainActor func perform() async throws -> String {
        let input = rewriteInputMessage(text)
        switch provider {
        case .anthropic:
            return try await AnthropicClient(apiKey: key).rewrite(text: input, systemPrompt: prompt, model: model)
        case .openai:
            return try await OpenAIClient(apiKey: key).rewrite(text: input, systemPrompt: prompt, model: model)
        case .chatgpt:
            guard let accountID else { throw ChatGPTError.notConnected }
            let service = ChatGPTSignInService()
            return try await service.authorized(accountID: accountID) { token in
                try await ChatGPTClient(accessToken: token, connectionID: accountID).rewrite(
                    text: input, systemPrompt: prompt, model: model, streamTransport: { try await ChatGPTHTTP.stream($0) })
            }
        }
    }
}
