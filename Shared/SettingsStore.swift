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
    var modelID: String { didSet { persist() } }
    var basePrompt: String { didSet { persist() } }
    var instructions: [Instruction] { didSet { persist() } }
    var selectedID: UUID? { didSet { persist() } }
    var autoRewrite: Bool { didSet { persist() } }

    init(defaults: UserDefaults = UserDefaults(suiteName: group)!) {
        self.defaults = defaults
        provider = RewriteProvider(rawValue: defaults.string(forKey: "provider") ?? "") ?? .anthropic
        modelID = defaults.string(forKey: "model") ?? ""
        basePrompt = defaults.string(forKey: "basePrompt") ?? Instruction.baseSystemPromptDefault
        let savedInstructions = defaults.data(forKey: "instructions").flatMap {
            try? JSONDecoder().decode([Instruction].self, from: $0)
        } ?? Instruction.defaults
        instructions = savedInstructions
        selectedID = defaults.string(forKey: "selectedID").flatMap(UUID.init(uuidString:)) ?? savedInstructions.first?.id
        autoRewrite = defaults.bool(forKey: "autoRewrite")
    }

    var selectedInstruction: Instruction? { instructions.first { $0.id == selectedID } ?? instructions.first }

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
