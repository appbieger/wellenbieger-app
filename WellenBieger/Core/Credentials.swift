import Foundation
import Security

/// Everything needed to sign in with a plugin.
struct Credentials: Codable, Equatable, Sendable {
    /// The values of the plugin's `signInFields` by field ID.
    var values: [String: String]
    /// The certificate the user confirmed for the address in `values`.
    var confirmedFingerprint: String?
    /// The public key of that certificate. `nil` if it was confirmed before ADR 0020.
    var confirmedPublicKey: String?

    /// Every plugin with a certificate has a field with this ID.
    private var address: String? { values["address"] }

    /// Takes over the certificate the user confirmed for the same address (ADR 0022).
    mutating func adoptCertificate(of other: Credentials?) {
        guard let other, other.confirmedFingerprint != nil, other.address == address else { return }
        confirmedFingerprint = other.confirmedFingerprint
        confirmedPublicKey = other.confirmedPublicKey
    }

    /// Whether the certificate is the confirmed one, or a renewed one of the same device: only the device that holds
    /// the private key can use a certificate with its public key.
    func trusts(_ certificate: ServerCertificate) -> Bool {
        if certificate.fingerprint == confirmedFingerprint { return true }
        guard let key = certificate.publicKey else { return false }
        return key == confirmedPublicKey
    }
}

protocol CredentialStore: Sendable {
    func load() throws -> Credentials?
    func save(_ credentials: Credentials) throws
    func delete() throws
}

/// Keeps the credentials of one plugin in a single Keychain item.
struct KeychainStore: CredentialStore {
    struct Failure: Error, Equatable {
        let status: OSStatus
    }

    let service: String
    let account: String

    private var item: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: account]
    }

    func load() throws -> Credentials? {
        var result: CFTypeRef?
        let status = SecItemCopyMatching(
            item.merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 } as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw Failure(status: status) }
        return try JSONDecoder().decode(Credentials.self, from: data)
    }

    func save(_ credentials: Credentials) throws {
        let data = try JSONEncoder().encode(credentials)
        var status = SecItemUpdate(item as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(item.merging([kSecValueData: data]) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw Failure(status: status) }
    }

    func delete() throws {
        let status = SecItemDelete(item as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure(status: status) }
    }
}
