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

    @MainActor init(text: String, settings: SettingsStore) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw RewriteFailure.emptySource }
        guard text.count <= 30_000 else { throw RewriteFailure.tooLong }
        guard let style = settings.selectedInstruction else { throw RewriteFailure.setup }
        let model = settings.modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = try CredentialStore.load(settings.provider)
        guard !key.isEmpty, !model.isEmpty, settings.provider != .chatgpt else { throw RewriteFailure.setup }
        self.text = text
        self.prompt = Instruction.composeSystemPrompt(base: settings.basePrompt, style: style.systemPrompt)
        self.provider = settings.provider
        self.model = model
        self.key = key
    }

    func perform() async throws -> String {
        let input = rewriteInputMessage(text)
        switch provider {
        case .anthropic:
            return try await AnthropicClient(apiKey: key).rewrite(text: input, systemPrompt: prompt, model: model)
        case .openai:
            return try await OpenAIClient(apiKey: key).rewrite(text: input, systemPrompt: prompt, model: model)
        case .chatgpt: throw RewriteFailure.setup
        }
    }
}
