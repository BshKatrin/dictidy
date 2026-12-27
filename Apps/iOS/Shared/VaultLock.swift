import Foundation
import Darwin
import DictidyCore

/// App and extension must never exchange the same rotating refresh token concurrently.
final class VaultLock {
    private let descriptor: Int32
    private init(_ descriptor: Int32) { self.descriptor = descriptor }
    deinit { flock(descriptor, LOCK_UN); close(descriptor) }

    static func acquire() async throws -> VaultLock {
        guard let directory = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SettingsStore.group) else {
            throw ChatGPTError.invalidResponse("Shared credential storage is unavailable. Check app signing.")
        }
        let descriptor = open(directory.appendingPathComponent("chatgpt-vault.lock").path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { throw ChatGPTError.invalidResponse("Couldn't lock shared credentials.") }
        for _ in 0..<400 {
            if flock(descriptor, LOCK_EX | LOCK_NB) == 0 { return VaultLock(descriptor) }
            do { try await Task.sleep(for: .milliseconds(100)) }
            catch { close(descriptor); throw error }
        }
        close(descriptor)
        throw ChatGPTError.invalidResponse("Another Dictidy process is updating credentials. Try again.")
    }
}
