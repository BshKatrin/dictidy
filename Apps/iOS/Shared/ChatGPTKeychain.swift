import Foundation
import DictidyCore

/// One atomic JSON vault; no credentials in UserDefaults or another application's storage.
enum KeychainService {
    static func load(account: String) -> Data? {
        guard let value = try? CredentialStore.load(.chatgpt), !value.isEmpty else { return nil }
        return Data(value.utf8)
    }
    static func exists(account: String) -> Bool {
        // A denied read must not be mistaken for a new empty vault.
        do { return !(try CredentialStore.load(.chatgpt)).isEmpty }
        catch { return true }
    }
    static func save(_ data: Data, account: String) throws {
        guard let value = String(data: data, encoding: .utf8) else { throw ChatGPTError.invalidResponse("Invalid credential vault.") }
        try CredentialStore.save(value, provider: .chatgpt)
    }
    static func delete(account: String) throws { try CredentialStore.save("", provider: .chatgpt) }
}
