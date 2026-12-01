import Foundation

/// Sends a request to a device. Plugins talk to the network or, in demo mode and tests, to a `Simulator`.
typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

/// Supports one kind of device or service (ADR 0009).
protocol Plugin: Sendable {
    static var id: String { get }
    /// What the user enters to sign in. The app builds the settings form from it.
    static var signInFields: [SignInField] { get }

    /// Takes the values of `signInFields` by field ID. Returns `nil` if one is missing or invalid.
    init?(signIn values: [String: String], transport: @escaping Transport)

    /// Signs in and returns what the plugin found.
    func signIn() async throws(PluginError) -> [StreamNode]
    func reading(of streamID: Stream.ID) async throws(PluginError) -> Reading
}

/// One value the user enters to sign in. All values are stored in the Keychain.
struct SignInField: Identifiable, Sendable {
    let id: String
    let label: LocalizedStringResource
    let isSecret: Bool
}

enum PluginError: Error, Equatable {
    case unreachable
    case unauthorized
    /// The user has to confirm the certificate with this SHA-256 fingerprint before the plugin can connect.
    case untrustedCertificate(fingerprint: String)

    var connectionState: Connection.State {
        switch self {
        case .unreachable, .untrustedCertificate: .unreachable
        case .unauthorized: .unauthorized
        }
    }
}
