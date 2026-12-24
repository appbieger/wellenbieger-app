import CryptoKit
import Foundation
import Security

/// What the app remembers of a certificate the user confirms.
struct ServerCertificate: Equatable, Sendable {
    /// SHA-256 of the whole certificate, as the device and browsers show it.
    let fingerprint: String
    /// SHA-256 of the public key. A certificate the device renews with the same key keeps it (ADR 0020).
    let publicKey: String?

    init(_ certificate: SecCertificate) {
        fingerprint = Self.hash(SecCertificateCopyData(certificate) as Data)
        publicKey = SecCertificateCopyKey(certificate)
            .flatMap { SecKeyCopyExternalRepresentation($0, nil) as Data? }
            .map(Self.hash)
    }

    private static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02X", $0) }.joined(separator: ":")
    }
}
