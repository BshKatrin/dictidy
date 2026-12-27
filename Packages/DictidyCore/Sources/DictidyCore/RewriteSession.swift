import Foundation
import Observation

/// A generation check protects against transports that finish after cancellation.
@available(macOS 14.0, iOS 17.0, *)
@MainActor @Observable
public final class RewriteSession {
    public private(set) var output = ""
    public private(set) var error: String?
    public private(set) var isRunning = false
    private var generation = UUID()
    private var task: Task<Void, Never>?

    public init() {}

    public func invalidate() {
        generation = UUID()
        task?.cancel()
        task = nil
        output = ""
        error = nil
        isRunning = false
    }

    public func start(operation: @escaping @MainActor () async throws -> String) {
        invalidate()
        isRunning = true
        let current = generation
        task = Task { [weak self] in
            do {
                let result = try await operation()
                guard let self, self.generation == current, !Task.isCancelled else { return }
                guard !result.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw OpenAIError.emptyResponse
                }
                self.output = result
                self.isRunning = false
                self.task = nil
            } catch {
                guard let self, self.generation == current, !Task.isCancelled else { return }
                self.error = error.localizedDescription
                self.isRunning = false
                self.task = nil
            }
        }
    }
}
