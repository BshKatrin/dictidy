import Foundation

/// Supported rewrite providers. The selected model determines which provider receives the source text.
public enum RewriteProvider: String, Codable, CaseIterable, Sendable {
    case anthropic
    case openai
    case chatgpt
    case appleIntelligence
    case appleShortcuts

    public static let apiKeyProviders: [Self] = [.anthropic, .openai]

    public var displayName: String {
        switch self {
        case .anthropic: return "Anthropic"
        case .openai: return "OpenAI"
        case .chatgpt: return "ChatGPT plan"
        case .appleIntelligence: return "Apple Intelligence"
        case .appleShortcuts: return "Apple Shortcuts"
        }
    }

    public var apiHost: String {
        switch self {
        case .anthropic: return "api.anthropic.com"
        case .openai, .chatgpt: return "api.openai.com"
        case .appleIntelligence: return "On-device"
        case .appleShortcuts: return "macOS Shortcuts"
        }
    }

    public var keyURL: URL? {
        switch self {
        case .anthropic: return URL(string: "https://console.anthropic.com/settings/keys")!
        case .openai: return URL(string: "https://platform.openai.com/api-keys")!
        case .chatgpt, .appleIntelligence, .appleShortcuts: return nil
        }
    }
}
