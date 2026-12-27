import Foundation

public enum ReasoningEffort: String, Sendable {
    case none, minimal, low, medium, high, xhigh, max

    public var label: String {
        switch self {
        case .xhigh: return "Extra high"
        case .max: return "Maximum"
        default: return rawValue.capitalized
        }
    }

    // The provider catalogs do not reliably expose the accepted effort levels.
    public static func options(provider: RewriteProvider, model: String) -> [Self] {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let id = trimmed.hasPrefix("ft:") ? String(trimmed.split(separator: ":").dropFirst().first ?? "") : trimmed
        let standard: [Self] = [.low, .medium, .high]
        let extended = standard + [.xhigh]
        let full = extended + [.max]

        func matches(_ family: String) -> Bool {
            id == family || id.hasPrefix(family + "-")
        }

        switch provider {
        case .appleIntelligence, .appleShortcuts, .compatible:
            return []
        case .anthropic:
            if matches("claude-opus-4-5") { return standard }
            if matches("claude-opus-4-6") || matches("claude-sonnet-4-6") { return standard + [.max] }
            let families = ["claude-opus-4-7", "claude-opus-4-8", "claude-opus-5",
                            "claude-sonnet-5", "claude-haiku-5-5", "claude-fable-5", "claude-mythos-5"]
            return families.contains(where: matches) ? full : []
        case .openai, .chatgpt:
            if id.contains("-chat") || id.contains("-instant") || id.contains("-realtime") { return [] }
            if matches("gpt-5-pro") || matches("o1-pro") { return [] }
            if ["gpt-5.2-pro", "gpt-5.4-pro", "gpt-5.5-pro"].contains(where: matches) {
                return [.medium, .high, .xhigh]
            }
            if id.contains("-pro") { return [] }
            if ["gpt-6-sol", "gpt-6-luna", "gpt-6.1-terra"].contains(where: matches) {
                return [.none] + full
            }
            if ["gpt-6-astra", "gpt-6.1-sol", "gpt-6.2-astra", "gpt-6.2-sol"].contains(where: matches) {
                return full
            }
            if matches("gpt-5.4") || matches("gpt-5.5") || matches("gpt-5.2") {
                return [.none] + extended
            }
            if matches("gpt-5.6") { return full }
            if matches("gpt-5.1") { return [.none] + standard }
            if matches("gpt-5") { return [.minimal] + standard }
            if ["o1", "o3", "o4-mini"].contains(where: matches) { return standard }
            return []
        }
    }
}
