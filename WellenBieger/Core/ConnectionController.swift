import Foundation
import Observation

/// Runs one connection: its credentials, its monitor, and its settings.
@MainActor
@Observable
final class ConnectionController: Identifiable {
    typealias MakePlugin = @MainActor (PluginKind, Credentials) -> (any Plugin)?

    nonisolated let id: String
    var settings: ConnectionSettings {
        didSet {
            guard settings != oldValue else { return }
            monitor?.manualScale = settings.scale
            settingsChanged()
        }
    }
    /// `nil` until the user signed in.
    private(set) var monitor: TrafficMonitor?
    private(set) var credentials: Credentials?
    /// The Keychain refused to read, save, or delete the credentials.
    private(set) var keychainFailed = false

    private let store: any CredentialStore
    private let makePlugin: MakePlugin
    private let settingsChanged: () -> Void
    private var polling: Task<Void, Never>?

    init(
        settings: ConnectionSettings, store: any CredentialStore, makePlugin: @escaping MakePlugin,
        settingsChanged: @escaping () -> Void
    ) {
        id = settings.id
        self.settings = settings
        self.store = store
        self.makePlugin = makePlugin
        self.settingsChanged = settingsChanged
    }

    /// The certificate the user has to confirm before the app can connect.
    var fingerprintToConfirm: String? {
        guard case .untrustedCertificate(let fingerprint, _) = monitor?.error else { return nil }
        return fingerprint
    }

    /// Another certificate than the one the user confirmed before for the same sign-in: another device may answer, for
    /// example in another network.
    var hasChangedCertificate: Bool { fingerprintToConfirm != nil && credentials?.confirmedFingerprint != nil }

    func start() {
        if settings.plugin.needsSignIn {
            access { credentials = try store.load() }
        } else {
            credentials = Credentials(values: [:])
        }
        restart()
    }

    func stop() {
        polling?.cancel()
        polling = nil
        monitor = nil
    }

    /// Stores the values and connects. Returns `false` if the plugin can't use them or the Keychain can't store them.
    func connect(with values: [String: String]) -> Bool {
        var new = Credentials(values: values)
        // A confirmed certificate belongs to the sign-in it was confirmed for.
        if values == credentials?.values {
            new.confirmedFingerprint = credentials?.confirmedFingerprint
            new.confirmedPublicKey = credentials?.confirmedPublicKey
        }
        guard makePlugin(settings.plugin, new) != nil else { return false }
        return save(new)
    }

    /// Goes back to earlier credentials, with their confirmed certificate, as when the user cancels the sheet.
    /// A certificate confirmed since then for the same sign-in stays confirmed. Returns `false` if the Keychain refuses.
    func restore(_ earlier: Credentials?) -> Bool {
        if let credentials, credentials.values == earlier?.values, credentials.confirmedFingerprint != nil { return true }
        guard earlier != credentials else { return true }
        guard let earlier else { return delete() }
        return save(earlier)
    }

    func confirmCertificate(_ fingerprint: String) {
        guard var new = credentials else { return }
        new.confirmedFingerprint = fingerprint
        new.confirmedPublicKey = nil
        // The key counts only if it belongs to the certificate the user saw.
        if case .untrustedCertificate(fingerprint, let publicKey) = monitor?.error { new.confirmedPublicKey = publicKey }
        _ = save(new)
    }

    /// Deletes the credentials and stops. Returns `false` if the Keychain can't delete them.
    func delete() -> Bool {
        if settings.plugin.needsSignIn { guard access({ try store.delete() }) else { return false } }
        credentials = nil
        stop()
        return true
    }

    private func save(_ new: Credentials) -> Bool {
        guard access({ try store.save(new) }) else { return false }
        credentials = new
        restart()
        return true
    }

    private func restart() {
        stop()
        guard let credentials, let plugin = makePlugin(settings.plugin, credentials) else { return }
        let monitor = TrafficMonitor(plugin: plugin, manualScale: settings.scale)
        self.monitor = monitor
        polling = Task { await monitor.run() }
    }

    @discardableResult
    private func access(_ body: () throws -> Void) -> Bool {
        do {
            try body()
            keychainFailed = false
        } catch {
            keychainFailed = true
        }
        return !keychainFailed
    }
}

#if DEBUG
extension ConnectionController {
    /// Shows a monitor without polling it, for screenshots.
    func show(_ monitor: TrafficMonitor, credentials: Credentials) {
        stop()
        self.monitor = monitor
        self.credentials = credentials
    }
}
#endif
