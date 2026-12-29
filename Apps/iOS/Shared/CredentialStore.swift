import Foundation
import Security
import DictidyCore

/// Shared access group is expanded at build time, so signed devices use the team's prefix.
enum CredentialStore {
    struct Failure: LocalizedError {
        let status: OSStatus
        var errorDescription: String? {
            "Keychain error: " + (SecCopyErrorMessageString(status, nil) as String? ?? String(status))
        }
    }

    private struct ServerCredential: Codable {
        let serverID: UUID
        let token: String
    }

    static func loadCompatibleToken(for server: CompatibleServerConfiguration) throws -> String {
        let value = try load(.compatible)
        guard !value.isEmpty else { return "" }
        let credential = try JSONDecoder().decode(ServerCredential.self, from: Data(value.utf8))
        return credential.serverID == server.id ? credential.token : ""
    }

    static func saveCompatibleToken(_ token: String, for server: CompatibleServerConfiguration) throws {
        let token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return try save("", provider: .compatible) }
        let credential = ServerCredential(serverID: server.id, token: token)
        let encoded = try JSONEncoder().encode(credential)
        try save(String(decoding: encoded, as: UTF8.self), provider: .compatible)
    }

    private static let sharedGroupSuffix = "com.bshkatrin.dictidy.ios.shared"

    /// Only pass `kSecAttrAccessGroup` when `SharedKeychainGroup` has an expanded `<TeamID>.` prefix.
    /// If `$(AppIdentifierPrefix)` expanded to empty (e.g. ad-hoc simulator builds or Info.plist builds
    /// without a resolved prefix), passing the bare suffix fails on device with `errSecMissingEntitlement`
    /// (-34018); omitting it lets iOS use the first `keychain-access-groups` entitlement automatically.
    static func resolvedAccessGroup(raw: String?, suffix: String = sharedGroupSuffix) -> String? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty, !raw.contains("$(") else {
            return nil
        }
        guard raw != suffix, raw.hasSuffix("." + suffix) else {
            return nil
        }
        return raw
    }

    private static func query(_ provider: RewriteProvider) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.bshkatrin.dictidy.ios",
            kSecAttrAccount as String: provider.rawValue
        ]
        if let group = resolvedAccessGroup(raw: Bundle.main.object(forInfoDictionaryKey: "SharedKeychainGroup") as? String) {
            query[kSecAttrAccessGroup as String] = group
        }
        return query
    }

    static func load(_ provider: RewriteProvider) throws -> String {
        var request = query(provider)
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return "" }
        guard status == errSecSuccess else { throw Failure(status: status) }
        guard let data = result as? Data, let value = String(data: data, encoding: .utf8) else {
            throw Failure(status: errSecDecode)
        }
        return value
    }

    static func save(_ value: String, provider: RewriteProvider) throws {
        let key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = query(provider)
        if key.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
            return
        }
        let values = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(query as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            var item = query.merging(values) { _, new in new }
            item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Failure(status: status) }
    }
}
