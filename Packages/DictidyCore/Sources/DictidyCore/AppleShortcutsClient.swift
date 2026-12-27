import Foundation

public enum AppleShortcutsError: LocalizedError, Equatable, Sendable {
    case notConfigured
    case shortcutNotFound(String)
    case failed(String)
    case emptyResponse

    public var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Add an Apple Shortcut in Settings → Rewrite first."
        case .shortcutNotFound(let name):
            return "Couldn't find the shortcut \"\(name)\". Check that it still exists in the Shortcuts app, or remove it in Settings → Rewrite."
        case .failed(let message):
            return "Apple Shortcut failed: \(message)"
        case .emptyResponse:
            return "The Apple Shortcut returned no text. Make sure it outputs text (for example from a Use Model → ChatGPT action)."
        }
    }
}

/// Pure parsing, prompt composition, and injectable execution for macOS Apple Shortcuts.
public struct AppleShortcutsClient: Sendable {
    public typealias ListRunner = @Sendable () async throws -> String
    public typealias RunRunner = @Sendable (_ shortcutName: String, _ prompt: String) async throws -> String

    /// Parse newline-delimited output from `/usr/bin/shortcuts list` into unique, sorted names.
    public static func parseShortcutList(_ output: String) -> [String] {
        var seen = Set<String>()
        var names: [String] = []
        for rawLine in output.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { continue }
            names.append(trimmed)
        }
        return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// Map user-enabled shortcut names into provider-qualified `RewriteModel` entries.
    public static func models(from shortcutNames: [String]) -> [RewriteModel] {
        var seen = Set<String>()
        return shortcutNames.compactMap { raw in
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, seen.insert(name).inserted else { return nil }
            return RewriteModel(provider: .appleShortcuts, modelID: name, displayName: name)
        }
    }

    /// Combine system instructions and wrapped source text into a single shortcut input string.
    public static func composePrompt(systemPrompt: String, userText: String) -> String {
        let system = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !system.isEmpty else { return userText }
        return system + "\n\n" + userText
    }

    public static func validateOutput(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AppleShortcutsError.emptyResponse }
        return trimmed
    }

    /// Map a failed `/usr/bin/shortcuts run` stderr/exit status to a structured error.
    public static func failureError(shortcutName: String, exitCode: Int32, stderr: String) -> AppleShortcutsError {
        let detail = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowered = detail.lowercased()
        if lowered.contains("couldn't find shortcut") || lowered.contains("could not find shortcut")
            || lowered.contains("no shortcut named") {
            return .shortcutNotFound(shortcutName)
        }
        let message = detail.isEmpty ? "exited with status \(exitCode)." : detail
        return .failed(message)
    }

    public static func listInstalled(runner: ListRunner) async throws -> [String] {
        parseShortcutList(try await runner())
    }

    public static func rewrite(shortcutName: String, text: String, systemPrompt: String,
                               runner: RunRunner) async throws -> String {
        let name = shortcutName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw AppleShortcutsError.notConfigured }
        let prompt = composePrompt(systemPrompt: systemPrompt, userText: text)
        let raw = try await runner(name, prompt)
        return try validateOutput(raw)
    }
}
