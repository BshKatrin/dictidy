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
    }
}
#endif
