import Foundation
import Observation

@MainActor @Observable
final class SettingsStore {
    nonisolated static let group = "group.com.bshkatrin.dictidy.ios"
    private let defaults: UserDefaults
    var provider: RewriteProvider {
        didSet {
            guard provider != oldValue else { return }
            defaults.set(modelID, forKey: "model." + oldValue.rawValue)
            modelID = defaults.string(forKey: "model." + provider.rawValue) ?? ""
            persist()
        }
    }
    private(set) var compatibleServer: CompatibleServerConfiguration?
    var modelID: String { didSet { persist() } }
    private var reasoningEfforts: [String: String]
    var basePrompt: String { didSet { persist() } }
    var instructions: [Instruction] { didSet { persist() } }
    var selectedID: UUID? { didSet { persist() } }
    var autoRewrite: Bool { didSet { persist() } }

    init(defaults: UserDefaults = UserDefaults(suiteName: group)!) {
        self.defaults = defaults
        provider = RewriteProvider(rawValue: defaults.string(forKey: "provider") ?? "") ?? .anthropic
        modelID = defaults.string(forKey: "model") ?? ""
        compatibleServer = defaults.data(forKey: "compatibleServer").flatMap {
            try? JSONDecoder().decode(CompatibleServerConfiguration.self, from: $0)
        }
        reasoningEfforts = defaults.dictionary(forKey: "reasoningEfforts") as? [String: String] ?? [:]
        basePrompt = defaults.string(forKey: "basePrompt") ?? Instruction.baseSystemPromptDefault
        let savedInstructions = defaults.data(forKey: "instructions").flatMap {
            try? JSONDecoder().decode([Instruction].self, from: $0)
        } ?? Instruction.defaults
        instructions = savedInstructions
        selectedID = defaults.string(forKey: "selectedID").flatMap(UUID.init(uuidString:)) ?? savedInstructions.first?.id
        autoRewrite = defaults.bool(forKey: "autoRewrite")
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
