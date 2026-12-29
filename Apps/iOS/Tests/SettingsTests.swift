#if canImport(UIKit)
import XCTest
@testable import Dictidy
import DictidyCore

final class SettingsTests: XCTestCase {
    @MainActor func testStyleOverridesStayBoundToTheirConnection() throws {
        let name = "dictidy-test-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = SettingsStore(defaults: defaults)
        settings.modelID = "claude-test"
        settings.provider = .openai
        settings.modelID = "ft:gpt-4.1:custom"
        let model = try XCTUnwrap(settings.styleModels.first { $0.provider == .openai })
        let style = Instruction(name: "Custom", systemPrompt: "Keep my tone.", modelOverrideID: model.id)
        settings.recordModels([RewriteModel(provider: .openai, modelID: "another-model", displayName: "Another")],
                              provider: .openai)
        XCTAssertEqual(try settings.resolvedModel(for: Instruction.defaults[0]).modelID, "ft:gpt-4.1:custom")
        XCTAssertTrue(SettingsStore(defaults: defaults).styleModels.contains { $0.modelID == "another-model" })
        settings.provider = .anthropic
        XCTAssertEqual(try settings.resolvedModel(for: style), model)
        XCTAssertEqual(try settings.resolvedModel(for: Instruction.defaults[0]).provider, .anthropic)
        XCTAssertEqual(style.duplicated().modelOverrideID, model.id)
        XCTAssertNotEqual(style.duplicated().id, style.id)

        defaults.set("account-a", forKey: "chatgpt.selectedAccount")
        let planStyle = Instruction(name: "Plan", systemPrompt: "", modelOverrideID: "chatgpt:account-a:gpt-test")
        XCTAssertEqual(try settings.resolvedModel(for: planStyle).connectionID, "account-a")
        defaults.set("account-b", forKey: "chatgpt.selectedAccount")
        XCTAssertThrowsError(try settings.resolvedModel(for: planStyle))
        let localStyle = Instruction(name: "Local", systemPrompt: "", modelOverrideID: "compatible:old-server:model")
        XCTAssertThrowsError(try settings.resolvedModel(for: localStyle))
        let invalid = Instruction(name: "Invalid", systemPrompt: "", modelOverrideID: "bad:model")
        XCTAssertThrowsError(try settings.resolvedModel(for: invalid))
    }

    @MainActor func testPresetMigrationRunsOnceAndPreservesCustomizations() throws {
        let name = "dictidy-test-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let custom = Instruction(name: "Friendly", systemPrompt: "My own prompt.")
        defaults.set(try JSONEncoder().encode([
            Instruction(name: "Formal", systemPrompt: Instruction.formalPrompt), custom
        ]), forKey: "instructions")
        defaults.set(Instruction.legacyBaseSystemPrompt, forKey: "basePrompt")
        let settings = SettingsStore(defaults: defaults)
        XCTAssertEqual(settings.basePrompt, Instruction.baseSystemPromptDefault)
        XCTAssertEqual(settings.instructions.first, custom)
        XCTAssertTrue(settings.instructions.contains { $0.name == "Rewrite" })
        settings.instructions = [custom]
        settings.basePrompt = ""
        let restored = SettingsStore(defaults: defaults)
        XCTAssertEqual(restored.instructions, [custom])
        XCTAssertEqual(restored.basePrompt, "")
    }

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

    @MainActor func testAppleIntelligenceProviderAndStyleOverride() throws {
        let name = "dictidy-test-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let available = SettingsStore(defaults: defaults, appleIntelligenceAvailable: { true })
        available.provider = .openai
        available.modelID = "gpt-4.1"
        XCTAssertTrue(available.styleModels.contains(AppleIntelligenceCatalog.onDeviceModel))
        available.provider = .appleIntelligence
        XCTAssertEqual(available.modelID, AppleIntelligenceCatalog.onDeviceModel.modelID)
        XCTAssertEqual(try available.resolvedModel(for: Instruction.defaults[0]), AppleIntelligenceCatalog.onDeviceModel)
        available.provider = .openai
        XCTAssertEqual(available.modelID, "gpt-4.1")

        let overrideStyle = Instruction(
            name: "Private",
            systemPrompt: "Clean up.",
            modelOverrideID: AppleIntelligenceCatalog.onDeviceModel.id
        )
        XCTAssertEqual(try available.resolvedModel(for: overrideStyle).provider, .appleIntelligence)

        let unavailable = SettingsStore(defaults: defaults, appleIntelligenceAvailable: { false })
        XCTAssertFalse(unavailable.styleModels.contains(AppleIntelligenceCatalog.onDeviceModel))
        unavailable.provider = .appleIntelligence
        XCTAssertEqual(try unavailable.resolvedModel(for: Instruction.defaults[0]), AppleIntelligenceCatalog.onDeviceModel)
    }

    func testSharedKeychainAccessGroupRequiresExpandedTeamPrefix() {
        // An expanded Team ID prefix is used verbatim.
        XCTAssertEqual(
            CredentialStore.resolvedAccessGroup(raw: "ABC1234567.com.bshkatrin.dictidy.ios.shared"),
            "ABC1234567.com.bshkatrin.dictidy.ios.shared"
        )
        // Missing prefix (when $(AppIdentifierPrefix) expands to empty) or literal macro must
        // return nil so SecItem calls fall back to the entitlement's default group instead of -34018.
        XCTAssertNil(CredentialStore.resolvedAccessGroup(raw: "com.bshkatrin.dictidy.ios.shared"))
        XCTAssertNil(CredentialStore.resolvedAccessGroup(raw: "$(AppIdentifierPrefix)com.bshkatrin.dictidy.ios.shared"))
        XCTAssertNil(CredentialStore.resolvedAccessGroup(raw: ""))
        XCTAssertNil(CredentialStore.resolvedAccessGroup(raw: nil))
    }

    @MainActor func testReloadSyncsCrossProcessChangesWithoutOverwriting() throws {
        let name = "dictidy-test-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let appSettings = SettingsStore(defaults: defaults)
        let extensionSettings = SettingsStore(defaults: defaults)

        // App configures provider, model, base prompt, and a new style.
        appSettings.provider = .openai
        appSettings.modelID = "gpt-4.1"
        appSettings.basePrompt = "Custom shared rules."
        appSettings.autoRewrite = true
        let added = appSettings.addStyle(name: "Concise", systemPrompt: "Be brief.")
        appSettings.selectedID = added.id

        // Extension reloads and picks up every change without overwriting defaults.
        extensionSettings.reload()
        XCTAssertEqual(extensionSettings.provider, .openai)
        XCTAssertEqual(extensionSettings.modelID, "gpt-4.1")
        XCTAssertEqual(extensionSettings.basePrompt, "Custom shared rules.")
        XCTAssertTrue(extensionSettings.autoRewrite)
        XCTAssertEqual(extensionSettings.selectedID, added.id)
        XCTAssertEqual(extensionSettings.selectedInstruction?.name, "Concise")

        // Extension switches selected style; app reloads and sees it.
        let firstID = try XCTUnwrap(extensionSettings.instructions.first?.id)
        extensionSettings.selectedID = firstID
        appSettings.reload()
        XCTAssertEqual(appSettings.selectedID, firstID)
    }

    @MainActor func testSelectedStyleRecoveryAndAddStyleSelection() throws {
        let name = "dictidy-test-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        // A stale selectedID pointing to a retired or deleted style falls back to the first valid style.
        let retired = Instruction(name: "Formal", systemPrompt: Instruction.formalPrompt)
        defaults.set(try JSONEncoder().encode([retired]), forKey: "instructions")
        defaults.set(retired.id.uuidString, forKey: "selectedID")
        let settings = SettingsStore(defaults: defaults)
        XCTAssertNotNil(settings.selectedID)
        XCTAssertTrue(settings.instructions.contains { $0.id == settings.selectedID })

        // Deleting all styles and adding a new one selects the newly added style.
        settings.instructions = []
        settings.selectedID = nil
        let fresh = settings.addStyle(name: "Fresh", systemPrompt: "Keep it natural.")
        XCTAssertEqual(settings.selectedID, fresh.id)
        XCTAssertEqual(settings.selectedInstruction, fresh)
    }

    @MainActor func testModelIDWhitespaceTrimming() throws {
        let name = "dictidy-test-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = SettingsStore(defaults: defaults)
        settings.provider = .openai
        settings.modelID = "   "
        XCTAssertTrue(settings.styleModels.filter { $0.provider == .openai }.isEmpty)
        XCTAssertThrowsError(try settings.resolvedModel(for: Instruction.defaults[0]))

        settings.modelID = " gpt-6-sol \n"
        XCTAssertEqual(try settings.resolvedModel(for: Instruction.defaults[0]).modelID, "gpt-6-sol")
        XCTAssertFalse(settings.reasoningEffortOptions.isEmpty)
    }

    @MainActor func testRewriteRequestValidationGuards() throws {
        let name = "dictidy-test-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let settings = SettingsStore(defaults: defaults)
        settings.provider = .appleIntelligence

        XCTAssertThrowsError(try RewriteRequest(text: "   \n\t ", settings: settings)) { error in
            XCTAssertEqual(error.localizedDescription, RewriteFailure.emptySource.errorDescription)
        }
        XCTAssertThrowsError(try RewriteRequest(text: String(repeating: "a", count: 30_001), settings: settings)) { error in
            XCTAssertEqual(error.localizedDescription, RewriteFailure.tooLong.errorDescription)
        }
        let valid = try RewriteRequest(text: "hello world", settings: settings)
        XCTAssertEqual(valid.provider, .appleIntelligence)
        XCTAssertEqual(valid.model, AppleIntelligenceCatalog.onDeviceModel.modelID)

        settings.instructions = []
        settings.selectedID = nil
        XCTAssertThrowsError(try RewriteRequest(text: "hello", settings: settings)) { error in
            XCTAssertEqual(error.localizedDescription, RewriteFailure.setup.errorDescription)
        }
    }
}
#endif
