import Foundation

/// Runtime availability of Apple's on-device FoundationModels framework.
public enum AppleIntelligenceStatus: Equatable, Sendable {
    case available
    case unsupportedOS
    case deviceNotEligible
    case appleIntelligenceNotEnabled
    case modelNotReady
    case unavailable(String)

    public var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }

    public var message: String {
        switch self {
        case .available:
            return "Runs on-device with Apple Foundation Models. Fast, free, and private — no account or API key needed."
        case .unsupportedOS:
            #if os(iOS)
            return "Requires iOS 26 or later with Apple Intelligence."
            #else
            return "Requires macOS 26 or later with Apple Intelligence."
            #endif
        case .deviceNotEligible:
            #if os(iOS)
            return "This iPhone isn't eligible for Apple Intelligence."
            #else
            return "This Mac isn't eligible for Apple Intelligence."
            #endif
        case .appleIntelligenceNotEnabled:
            #if os(iOS)
            return "Turn on Apple Intelligence in iPhone Settings → Apple Intelligence & Siri, then tap Recheck."
            #else
            return "Turn on Apple Intelligence in System Settings → Apple Intelligence & Siri, then click Recheck."
            #endif
        case .modelNotReady:
            return "Apple Intelligence is still downloading or preparing its on-device model. Try again shortly."
        case .unavailable(let reason):
            #if os(iOS)
            return reason.isEmpty ? "Apple Intelligence is currently unavailable on this iPhone." : reason
            #else
            return reason.isEmpty ? "Apple Intelligence is currently unavailable on this Mac." : reason
            #endif
        }
    }
}

public enum AppleIntelligenceError: LocalizedError, Equatable, Sendable {
    case unavailable(AppleIntelligenceStatus)
    case emptyResponse
    case contextWindowExceeded
    case guardrailViolation
    case failed(String)

    public var errorDescription: String? {
        switch self {
        case .unavailable(let status):
            return "Apple Intelligence isn't available: \(status.message)"
        case .emptyResponse:
            return "Apple Intelligence returned an empty rewrite. Your original text has been kept."
        case .contextWindowExceeded:
            return "That selection is too long for Apple's on-device model. Try shorter text or choose a cloud model."
        case .guardrailViolation:
            return "Apple Intelligence declined to rewrite this text. Your original text has been kept."
        case .failed(let message):
            return "Apple Intelligence rewrite failed: \(message)"
        }
    }
}

/// Pure catalog and output validation for Apple's on-device FoundationModels provider.
public enum AppleIntelligenceCatalog {
    public static let onDeviceModel = RewriteModel(
        provider: .appleIntelligence,
        modelID: "on-device",
        displayName: "On-Device"
    )

    public static func models(for status: AppleIntelligenceStatus) -> [RewriteModel] {
        status.isAvailable ? [onDeviceModel] : []
    }

    public static func validateOutput(_ text: String) throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AppleIntelligenceError.emptyResponse }
        return trimmed
    }
}
