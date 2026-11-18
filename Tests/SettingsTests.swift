#if canImport(UIKit)
import XCTest
@testable import Dictidy

final class SettingsTests: XCTestCase {
    @MainActor func testProviderModelIsolationAndPersistence() throws {
        let name = "dictidy-test-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = SettingsStore(defaults: defaults)
        settings.modelID = "anthropic-model"
        settings.provider = .openai
        XCTAssertEqual(settings.modelID, "")
        settings.modelID = "openai-model"
        settings.provider = .anthropic
        XCTAssertEqual(settings.modelID, "anthropic-model")
        settings.autoRewrite = true
        settings.instructions = [Instruction(name: "Custom", systemPrompt: "Keep my tone.")]
        settings.selectedID = settings.instructions.first?.id
        let restored = SettingsStore(defaults: defaults)
        XCTAssertTrue(restored.autoRewrite)
        XCTAssertEqual(restored.selectedInstruction?.name, "Custom")
        XCTAssertEqual(restored.modelID, "anthropic-model")
        XCTAssertEqual(restored.provider, .anthropic)

        settings.provider = .openai
        settings.modelID = "gpt-6-sol"
        settings.reasoningEffort = ReasoningEffort.none
        settings.modelID = "gpt-4.1"
        XCTAssertTrue(settings.reasoningEffortOptions.isEmpty)
        XCTAssertNil(settings.reasoningEffort)
        settings.modelID = "gpt-6-sol"
        XCTAssertEqual(SettingsStore(defaults: defaults).reasoningEffort, ReasoningEffort.none)
        settings.provider = .chatgpt
        settings.modelID = "gpt-6-sol"
        XCTAssertNil(settings.reasoningEffort)
    }
}
#endif
