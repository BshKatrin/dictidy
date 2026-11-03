import Foundation
import Security

/// Shared access group is expanded at build time, so signed devices use the team's prefix.
enum CredentialStore {
    struct Failure: LocalizedError {
        let status: OSStatus
        var errorDescription: String? {
            "Keychain error: " + (SecCopyErrorMessageString(status, nil) as String? ?? String(status))
        }
    }

    private static func query(_ provider: RewriteProvider) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.bshkatrin.dictidy.ios",
            kSecAttrAccount as String: provider.rawValue
        ]
        if let group = Bundle.main.object(forInfoDictionaryKey: "SharedKeychainGroup") as? String,
           !group.hasPrefix("$") {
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
