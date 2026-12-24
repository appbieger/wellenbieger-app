import Foundation

/// Sends a request to a device. Plugins talk to the network or, in the demo and tests, to a `Simulator`.
typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

/// Supports one kind of device or service (ADR 0009).
protocol Plugin: Sendable {
    static var id: String { get }
    /// What the user enters to sign in. The app builds the settings form from it.
    static var signInFields: [SignInField] { get }
    /// How long to wait between two readings.
    static var pollInterval: Duration { get }
    /// How far the graph runs behind the clock in seconds, so that new samples slide in instead of appearing.
    static var graphDelay: TimeInterval { get }

    /// The device's own web interface for these sign-in values, or `nil` if it has none.
    static func webInterface(signIn values: [String: String]) -> URL?

    /// Takes the values of `signInFields` by field ID. Returns `nil` if one is missing or invalid.
    init?(signIn values: [String: String], transport: @escaping Transport)

    /// Signs in and returns what the plugin found.
    func signIn() async throws(PluginError) -> [StreamNode]
    func reading(of streamID: Stream.ID) async throws(PluginError) -> Reading
}

extension Plugin {
    static var pollInterval: Duration { .seconds(1) }
    static var graphDelay: TimeInterval { 1 }
    static func webInterface(signIn values: [String: String]) -> URL? { nil }
}

/// One value the user enters to sign in. All values are stored in the Keychain.
struct SignInField: Identifiable, Sendable {
    let id: String
    let label: LocalizedStringResource
    let isSecret: Bool
    /// An example of a valid value, shown in the empty field.
    var prompt: LocalizedStringResource?
    /// What a new connection starts with.
    var defaultValue: String?
}

/// Why a plugin couldn't deliver: one case for each thing the user can do about it (ADR 0013).
enum PluginError: Error, Equatable {
    case hostNotFound
    /// The Mac has no network, or the user denied access to the local network.
    case offline
    /// The device refuses the connection, doesn't answer in time, or the connection was lost.
    case unreachable
    /// The user has to confirm the certificate with this SHA-256 fingerprint before the plugin can connect.
    case untrustedCertificate(fingerprint: String, publicKey: String? = nil)
    case insecureConnection
    case unauthorized
    case forbidden
    case deviceBusy
    case rateLimited(retryAfter: TimeInterval?)
    /// The answer doesn't come from the expected kind of device, or it is damaged.
    case unexpectedResponse
    case noThroughput
    /// The app cancelled the request. This says nothing about the connection.
    case cancelled

    /// `nil` if the error doesn't change the connection state.
    var connectionState: Connection.State? {
        switch self {
        case .unauthorized, .forbidden: .unauthorized
        case .cancelled: nil
        case .hostNotFound, .offline, .unreachable, .untrustedCertificate, .insecureConnection, .deviceBusy,
            .rateLimited, .unexpectedResponse, .noThroughput:
            .unreachable
        }
    }

    /// An error thrown by a `Transport`.
    init(transportError error: any Error) {
        switch error {
        case let error as PluginError: self = error
        case is CancellationError: self = .cancelled
        case let error as URLError: self.init(error.code)
        default: self = .unreachable
        }
    }

    private init(_ code: URLError.Code) {
        self = switch code {
        case .cannotFindHost, .dnsLookupFailed: .hostNotFound
        case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff: .offline
        case .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted,
            .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid, .clientCertificateRejected,
            .clientCertificateRequired, .appTransportSecurityRequiresSecureConnection:
            .insecureConnection
        case .badServerResponse, .cannotParseResponse, .cannotDecodeRawData, .cannotDecodeContentData:
            .unexpectedResponse
        case .cancelled: .cancelled
        default: .unreachable
        }
    }

    /// `nil` if the response is a success.
    init?(response: HTTPURLResponse) {
        switch response.statusCode {
        case 200..<300: return nil
        case 401: self = .unauthorized
        case 403: self = .forbidden
        case 408, 500...: self = .deviceBusy
        case 429:
            let seconds = response.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init)
            self = .rateLimited(retryAfter: seconds.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil })
        default: self = .unexpectedResponse
        }
    }
}
