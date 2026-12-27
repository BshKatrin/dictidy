import Foundation
import DictidyCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Runtime adapter for Apple's on-device FoundationModels framework (iOS 26+).
/// Compiles cleanly against older deployment targets via `canImport(FoundationModels)` and availability guards.
enum AppleIntelligenceService {
    static func availability() -> AppleIntelligenceStatus {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            let model = SystemLanguageModel(
                useCase: .general,
                guardrails: .permissiveContentTransformations
            )
            switch model.availability {
            case .available:
                return .available
            case .unavailable(.deviceNotEligible):
                return .deviceNotEligible
            case .unavailable(.appleIntelligenceNotEnabled):
                return .appleIntelligenceNotEnabled
            case .unavailable(.modelNotReady):
                return .modelNotReady
            @unknown default:
                return .unavailable("Apple Intelligence is currently unavailable on this iPhone.")
            }
        }
        #endif
        return .unsupportedOS
    }

    static func rewrite(text: String, systemPrompt: String) async throws -> String {
        try Task.checkCancellation()
        let status = availability()
        guard status.isAvailable else { throw AppleIntelligenceError.unavailable(status) }

        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            let model = SystemLanguageModel(
                useCase: .general,
                guardrails: .permissiveContentTransformations
            )
            let session = LanguageModelSession(model: model, instructions: systemPrompt)
            do {
                let response = try await session.respond(to: text)
                try Task.checkCancellation()
                return try AppleIntelligenceCatalog.validateOutput(response.content)
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as AppleIntelligenceError {
                throw error
            } catch {
                throw mapError(error)
            }
        }
        #endif

        throw AppleIntelligenceError.unavailable(.unsupportedOS)
    }

    #if canImport(FoundationModels)
    @available(iOS 26.0, macOS 26.0, *)
    private static func mapError(_ error: Error) -> AppleIntelligenceError {
        #if compiler(>=6.4)
        if #available(iOS 27.0, macOS 27.0, *), let lmError = error as? LanguageModelError {
            switch lmError {
            case .contextSizeExceeded:
                return .contextWindowExceeded
            case .guardrailViolation, .refusal:
                return .guardrailViolation
            default:
                return .failed(lmError.localizedDescription)
            }
        }
        #endif
        if let genError = error as? LanguageModelSession.GenerationError {
            switch genError {
            case .exceededContextWindowSize:
                return .contextWindowExceeded
            case .guardrailViolation, .refusal:
                return .guardrailViolation
            case .assetsUnavailable:
                return .unavailable(.modelNotReady)
            default:
                return .failed(genError.localizedDescription)
            }
        }
        return .failed(error.localizedDescription)
    }
    #endif
}
