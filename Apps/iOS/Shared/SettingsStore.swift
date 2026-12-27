import Foundation
import Observation
import DictidyCore

@MainActor @Observable
final class SettingsStore {
    nonisolated static let group = "group.com.bshkatrin.dictidy.ios"
    private let defaults: UserDefaults
    private let appleIntelligenceAvailable: () -> Bool
    var provider: RewriteProvider {
        didSet {
            guard provider != oldValue else { return }
            defaults.set(modelID, forKey: "model." + oldValue.rawValue)
            if provider == .appleIntelligence {
                modelID = AppleIntelligenceCatalog.onDeviceModel.modelID
            } else {
                modelID = defaults.string(forKey: "model." + provider.rawValue) ?? ""
            }
            persist()
        }
    }
    private(set) var compatibleServer: CompatibleServerConfiguration?
    var modelID: String { didSet { persist() } }
    private var reasoningEfforts: [String: String]
    var basePrompt: String { didSet { persist() } }
    var instructions: [Instruction] { didSet { persist() } }
    var selectedID: UUID? { didSet { persist() } }
    private(set) var discoveredModels: [RewriteModel]
    var autoRewrite: Bool { didSet { persist() } }

    init(defaults: UserDefaults = UserDefaults(suiteName: group)!,
         appleIntelligenceAvailable: @escaping () -> Bool = { AppleIntelligenceService.availability().isAvailable }) {
        self.defaults = defaults
        self.appleIntelligenceAvailable = appleIntelligenceAvailable
        let decodedProvider = RewriteProvider(rawValue: defaults.string(forKey: "provider") ?? "")
        let savedProvider = decodedProvider.flatMap {
            RewriteProvider.supportedOnCurrentPlatform.contains($0) ? $0 : nil
        } ?? .anthropic
        provider = savedProvider
        let savedModel = defaults.string(forKey: "model") ?? ""
        modelID = savedProvider == .appleIntelligence && savedModel.isEmpty
            ? AppleIntelligenceCatalog.onDeviceModel.modelID : savedModel
        compatibleServer = defaults.data(forKey: "compatibleServer").flatMap {
            try? JSONDecoder().decode(CompatibleServerConfiguration.self, from: $0)
        }
        discoveredModels = defaults.data(forKey: "discoveredModels").flatMap {
            try? JSONDecoder().decode([RewriteModel].self, from: $0)
        } ?? []
        reasoningEfforts = defaults.dictionary(forKey: "reasoningEfforts") as? [String: String] ?? [:]
        basePrompt = Instruction.migratedBaseSystemPrompt(defaults.string(forKey: "basePrompt"))
        let savedInstructions = defaults.data(forKey: "instructions").flatMap {
            try? JSONDecoder().decode([Instruction].self, from: $0)
        } ?? Instruction.defaults
        instructions = defaults.integer(forKey: "instructionsRevision") < Instruction.defaultsRevision
            ? Instruction.migratedDefaults(savedInstructions) : savedInstructions
        selectedID = defaults.string(forKey: "selectedID").flatMap(UUID.init(uuidString:)) ?? savedInstructions.first?.id
        autoRewrite = defaults.bool(forKey: "autoRewrite")
        persist()
        defaults.set(Instruction.defaultsRevision, forKey: "instructionsRevision")
    }

    var reasoningEffortOptions: [ReasoningEffort] {
        ReasoningEffort.options(provider: provider, model: modelID)
    }

    var reasoningEffort: ReasoningEffort? {
        get {
            guard let raw = reasoningEfforts[reasoningKey], let effort = ReasoningEffort(rawValue: raw),
                  reasoningEffortOptions.contains(effort) else { return nil }
            return effort
        }
        set {
            reasoningEfforts[reasoningKey] = newValue?.rawValue
            defaults.set(reasoningEfforts, forKey: "reasoningEfforts")
        }
    }

    func reasoningEffort(provider: RewriteProvider, model: String) -> ReasoningEffort? {
        guard let raw = reasoningEfforts[provider.rawValue + ":" + model],
              let effort = ReasoningEffort(rawValue: raw),
              ReasoningEffort.options(provider: provider, model: model).contains(effort) else { return nil }
        return effort
    }

    /// Choices include each provider's manually configured model; credentials are read only on use.
    var styleModels: [RewriteModel] {
        let onDevice = appleIntelligenceAvailable() ? [AppleIntelligenceCatalog.onDeviceModel] : []
        let configured: [RewriteModel] = RewriteProvider.supportedOnCurrentPlatform.compactMap { provider in
            guard provider != .appleIntelligence else { return nil }
            let id = provider == self.provider ? modelID : defaults.string(forKey: "model." + provider.rawValue) ?? ""
            guard !id.isEmpty else { return nil }
            let connection: String?
            switch provider {
            case .chatgpt: connection = defaults.string(forKey: "chatgpt.selectedAccount")
            case .compatible: connection = compatibleServer?.id.uuidString
            default: connection = nil
            }
            if (provider == .chatgpt || provider == .compatible), connection == nil { return nil }
            return RewriteModel(provider: provider, modelID: id, displayName: id, connectionID: connection)
        }
        let catalog = onDevice + discoveredModels.filter { model in
            switch model.provider {
            case .chatgpt: return model.connectionID == defaults.string(forKey: "chatgpt.selectedAccount")
            case .compatible: return model.connectionID == compatibleServer?.id.uuidString
            case .appleIntelligence: return false
            default: return true
            }
        }
        return catalog + configured.filter { model in !catalog.contains { $0.id == model.id } }
    }

    func recordModels(_ models: [RewriteModel], provider: RewriteProvider) {
        discoveredModels.removeAll { $0.provider == provider }
        discoveredModels.append(contentsOf: models)
        defaults.set(try? JSONEncoder().encode(discoveredModels), forKey: "discoveredModels")
    }

    func resolvedModel(for style: Instruction) throws -> RewriteModel {
        if let override = style.modelOverrideID {
            guard let model = RewriteModel(selectionID: override) else {
                throw RewriteFailure.modelUnavailable(override)
            }
            if model.provider == .chatgpt,
               model.connectionID != defaults.string(forKey: "chatgpt.selectedAccount") {
                throw RewriteFailure.modelUnavailable(override)
            }
            if model.provider == .compatible, model.connectionID != compatibleServer?.id.uuidString {
                throw RewriteFailure.modelUnavailable(override)
            }
            return model
        }
        if provider == .appleIntelligence {
            return AppleIntelligenceCatalog.onDeviceModel
        }
        guard let model = styleModels.first(where: { $0.provider == provider && $0.modelID == modelID }) else {
            throw RewriteFailure.setup
        }
        return model
    }

    private var reasoningKey: String {
        provider.rawValue + ":" + modelID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var selectedInstruction: Instruction? { instructions.first { $0.id == selectedID } ?? instructions.first }

    func saveCompatibleServer(address: String, token: String) throws {
        let candidate = try CompatibleServerConfiguration(address: address)
        let previous = compatibleServer
        let server: CompatibleServerConfiguration
        if let previous, previous.baseURL == candidate.baseURL {
            server = previous
        } else {
            server = candidate
        }
        let data = try JSONEncoder().encode(server)
        try CredentialStore.saveCompatibleToken(token, for: server)
        if server != previous {
            modelID = ""
        }
        defaults.set(data, forKey: "compatibleServer")
        compatibleServer = server
    }

    private func persist() {
        defaults.set(provider.rawValue, forKey: "provider")
        defaults.set(modelID, forKey: "model")
        defaults.set(modelID, forKey: "model." + provider.rawValue)
        defaults.set(basePrompt, forKey: "basePrompt")
        defaults.set(try? JSONEncoder().encode(instructions), forKey: "instructions")
        defaults.set(selectedID?.uuidString, forKey: "selectedID")
        defaults.set(autoRewrite, forKey: "autoRewrite")
    }
}
