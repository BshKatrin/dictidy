import Foundation
import Observation
import DictidyCore

@MainActor @Observable
final class SettingsStore {
    nonisolated static let group = "group.com.bshkatrin.dictidy.ios"
    nonisolated static var sharedDefaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }
    private let defaults: UserDefaults
    private let appleIntelligenceAvailable: () -> Bool
    private var isReloading = false
    var provider: RewriteProvider {
        didSet {
            guard !isReloading, provider != oldValue else { return }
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
    var modelID: String { didSet { if !isReloading { persist() } } }
    private var reasoningEfforts: [String: String]
    var basePrompt: String { didSet { if !isReloading { persist() } } }
    var instructions: [Instruction] { didSet { if !isReloading { persist() } } }
    var selectedID: UUID? { didSet { if !isReloading { persist() } } }
    private(set) var discoveredModels: [RewriteModel]
    var autoRewrite: Bool { didSet { if !isReloading { persist() } } }

    init(defaults: UserDefaults = SettingsStore.sharedDefaults,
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
        let migratedInstructions = defaults.integer(forKey: "instructionsRevision") < Instruction.defaultsRevision
            ? Instruction.migratedDefaults(savedInstructions) : savedInstructions
        instructions = migratedInstructions
        let savedSelectedID = defaults.string(forKey: "selectedID").flatMap(UUID.init(uuidString:))
        selectedID = savedSelectedID.flatMap { id in
            migratedInstructions.contains { $0.id == id } ? id : nil
        } ?? migratedInstructions.first?.id
        autoRewrite = defaults.bool(forKey: "autoRewrite")
        persist()
        defaults.set(Instruction.defaultsRevision, forKey: "instructionsRevision")
    }

    /// Re-reads persisted state from shared App Group preferences without overwriting changes made
    /// in the other process (containing app vs. Translate extension).
    func reload() {
        isReloading = true
        defer { isReloading = false }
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
        instructions = savedInstructions
        let savedSelectedID = defaults.string(forKey: "selectedID").flatMap(UUID.init(uuidString:))
        selectedID = savedSelectedID.flatMap { id in
            savedInstructions.contains { $0.id == id } ? id : nil
        } ?? savedInstructions.first?.id
        autoRewrite = defaults.bool(forKey: "autoRewrite")
    }

    @discardableResult
    func addStyle(name: String = "New style", systemPrompt: String = "Improve clarity while preserving meaning.") -> Instruction {
        let style = Instruction(name: name, systemPrompt: systemPrompt)
        instructions.append(style)
        if selectedID == nil || !instructions.contains(where: { $0.id == selectedID }) {
            selectedID = style.id
        }
        return style
    }

    var reasoningEffortOptions: [ReasoningEffort] {
        ReasoningEffort.options(provider: provider, model: modelID.trimmingCharacters(in: .whitespacesAndNewlines))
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
            let id = (provider == self.provider ? modelID : defaults.string(forKey: "model." + provider.rawValue) ?? "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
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
        let trimmedModelID = modelID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedModelID.isEmpty,
              let model = styleModels.first(where: { $0.provider == provider && $0.modelID == trimmedModelID }) else {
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
