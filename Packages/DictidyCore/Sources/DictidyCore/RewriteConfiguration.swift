import Foundation

public enum RewriteConfigurationError: LocalizedError, Equatable {
    case defaultModelUnavailable
    case modelUnavailable(String)

    public var errorDescription: String? {
        switch self {
        case .defaultModelUnavailable:
            #if os(iOS)
            return "Choose a default model in Dictidy → Settings → Rewrite provider, or set a model for this style in Dictidy → Settings → Writing styles."
            #else
            return "Choose a default model in Settings → Rewrite, or set a model for this instruction in Settings → Instructions."
            #endif
        case .modelUnavailable(let id):
            #if os(iOS)
            return "The selected model (\(id)) is unavailable. Check its connection or refresh models in Dictidy → Settings → Rewrite provider. You can also choose another model or Use default for this style in Dictidy → Settings → Writing styles."
            #else
            return "The selected model (\(id)) is unavailable. Check its connection or refresh models in Settings → Rewrite. You can also choose another model or Use default for this instruction in Settings → Instructions."
            #endif
        }
    }
}

/// An immutable snapshot so changing settings cannot redirect an operation already in progress.
public struct RewriteConfiguration: Equatable {
    public let instruction: Instruction
    public let model: RewriteModel
    public let systemPrompt: String

    public init(instruction: Instruction, defaultModelID: String, models: [RewriteModel],
                configuredProviders: Set<RewriteProvider>, baseSystemPrompt: String) throws {
        let id = instruction.modelOverrideID ?? defaultModelID
        guard let model = Self.availableModel(id, models: models, configuredProviders: configuredProviders) else {
            if let override = instruction.modelOverrideID { throw RewriteConfigurationError.modelUnavailable(override) }
            throw RewriteConfigurationError.defaultModelUnavailable
        }
        self.instruction = instruction
        self.model = model
        systemPrompt = Instruction.composeSystemPrompt(base: baseSystemPrompt, style: instruction.systemPrompt)
    }

    /// Recheck the captured model before sending text, without resolving a different model or provider.
    public func validateAvailability(models: [RewriteModel], configuredProviders: Set<RewriteProvider>) throws {
        guard Self.availableModel(model.id, models: models, configuredProviders: configuredProviders) != nil else {
            throw RewriteConfigurationError.modelUnavailable(model.id)
        }
    }

    private static func availableModel(_ id: String, models: [RewriteModel],
                                       configuredProviders: Set<RewriteProvider>) -> RewriteModel? {
        models.first { $0.id == id && configuredProviders.contains($0.provider) }
    }
}
