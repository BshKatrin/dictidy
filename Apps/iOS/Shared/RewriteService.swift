import Foundation
import DictidyCore

enum RewriteFailure: LocalizedError {
    case setup, emptySource, tooLong
    case modelUnavailable(String)
    var errorDescription: String? {
        switch self {
        case .modelUnavailable(let id):
            return "The style’s model (\(id)) is unavailable. Open Dictidy → Settings, reconnect its account or server, or edit the style’s Model and choose Use default."
        case .setup: return "Open Dictidy → Settings, configure a provider and model, and choose a writing style."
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
    let reasoningEffort: ReasoningEffort?
    let key: String
    let accountID: String?
    let compatibleServer: CompatibleServerConfiguration?

    @MainActor init(text: String, settings: SettingsStore) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw RewriteFailure.emptySource }
        guard text.count <= 30_000 else { throw RewriteFailure.tooLong }
        guard let style = settings.selectedInstruction else { throw RewriteFailure.setup }
        let selection = try settings.resolvedModel(for: style)
        let model = selection.modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        let accountID = selection.provider == .chatgpt ? selection.connectionID : nil
        guard !model.isEmpty else { throw RewriteFailure.setup }
        compatibleServer = settings.compatibleServer
        switch selection.provider {
        case .chatgpt:
            guard accountID != nil else { throw ChatGPTError.notConnected }
            key = ""
        case .appleIntelligence:
            key = ""
        case .compatible:
            guard let compatibleServer else { throw CompatibleServerError.invalidAddress }
            key = try CredentialStore.loadCompatibleToken(for: compatibleServer)
        case .anthropic, .openai:
            key = try CredentialStore.load(selection.provider)
            guard !key.isEmpty else { throw RewriteFailure.setup }
        case .appleShortcuts:
            throw RewriteFailure.modelUnavailable(selection.id)
        }
        self.accountID = accountID
        self.text = text
        self.prompt = Instruction.composeSystemPrompt(base: settings.basePrompt, style: style.systemPrompt)
        self.provider = selection.provider
        self.model = model
        reasoningEffort = settings.reasoningEffort(provider: selection.provider, model: model)
    }

    @MainActor func perform() async throws -> String {
        let input = rewriteInputMessage(text)
        switch provider {
        case .anthropic:
            return try await AnthropicClient(apiKey: key).rewrite(
                text: input, systemPrompt: prompt, model: model, reasoningEffort: reasoningEffort)
        case .openai:
            return try await OpenAIClient(apiKey: key).rewrite(
                text: input, systemPrompt: prompt, model: model, reasoningEffort: reasoningEffort)
        case .appleIntelligence:
            return try await AppleIntelligenceService.rewrite(text: input, systemPrompt: prompt)
        case .compatible:
            guard let compatibleServer else { throw CompatibleServerError.invalidAddress }
            let client = CompatibleServerClient(configuration: compatibleServer, token: key) {
                try await CompatibleServerHTTP.session.data(for: $0)
            }
            return try await client.rewrite(text: input, systemPrompt: prompt, model: model)
        case .chatgpt:
            guard let accountID else { throw ChatGPTError.notConnected }
            let service = ChatGPTSignInService()
            return try await service.authorized(accountID: accountID) { token in
                try await ChatGPTClient(accessToken: token, connectionID: accountID).rewrite(
                    text: input, systemPrompt: prompt, model: model, reasoningEffort: reasoningEffort,
                    streamTransport: { try await ChatGPTHTTP.stream($0) })
            }
        case .appleShortcuts:
            throw RewriteFailure.modelUnavailable(model)
        }
    }
}
