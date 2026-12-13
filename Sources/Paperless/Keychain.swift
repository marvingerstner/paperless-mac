import Foundation
import Security

/// Stores secrets in the macOS keychain: the API token (keyed by server address) and the app lock.
enum Keychain {
    static let tokenService = "de.marvin-gerstner.paperless-mac.token"
    static let lockService = "de.marvin-gerstner.paperless-mac.lock"

    private static func query(_ account: String, service: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    static func save(_ value: String, account: String, service: String = tokenService,
                     label: String = "Paperless API-Token") {
        delete(account: account, service: service)
        var q = query(account, service: service)
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrLabel as String] = label
        SecItemAdd(q as CFDictionary, nil)
    }

    static func load(account: String, service: String = tokenService) -> String? {
        var q = query(account, service: service)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    static func delete(account: String, service: String = tokenService) {
        SecItemDelete(query(account, service: service) as CFDictionary)
    }
}
