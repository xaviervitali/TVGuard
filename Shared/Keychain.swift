import Foundation
import Security

/// Stores VPN configuration files (which contain private keys) in the Keychain.
/// The app and the tunnel extension share the `keychain-access-groups` entitlement,
/// whose first group is the default, so both can read the same items.
enum Keychain {
    private static let service = "com.xaviervitali.TVGuard.config"

    /// Saves `text` and returns a persistent reference to it (stored in the VPN profile).
    static func save(_ text: String) throws -> Data {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: UUID().uuidString,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock,
            kSecValueData: Data(text.utf8),
            kSecReturnPersistentRef: true,
        ]
        var result: CFTypeRef?
        let status = SecItemAdd(query as CFDictionary, &result)
        guard status == errSecSuccess, let ref = result as? Data else { throw KeychainError(status: status) }
        return ref
    }

    static func load(_ reference: Data) -> String? {
        let query: [CFString: Any] = [
            kSecValuePersistentRef: reference,
            kSecReturnData: true,
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(_ reference: Data) {
        SecItemDelete([kSecValuePersistentRef: reference] as CFDictionary)
    }
}

struct KeychainError: LocalizedError {
    let status: OSStatus
    var errorDescription: String? {
        let message = SecCopyErrorMessageString(status, nil) as String? ?? "\(status)"
        return String(localized: "Could not save the profile securely (\(message)).")
    }
}
