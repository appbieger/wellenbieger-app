import Foundation
import Observation

/// Runs the monitor that fits the settings and the stored credentials.
@MainActor
@Observable
final class AppSession {
    typealias MakePlugin = @MainActor (PluginKind, Credentials) -> (any Plugin)?
    /// Each plugin keeps its own credentials.
    typealias MakeStore = @MainActor (PluginKind) -> any CredentialStore

    let settings: AppSettings
    /// `nil` until the app is set up.
    private(set) var monitor: TrafficMonitor?
    private(set) var credentials: Credentials?
    /// The Keychain refused to read, save, or delete the credentials.
    private(set) var keychainFailed = false

    private let makeStore: MakeStore
    private let makePlugin: MakePlugin
    private var polling: Task<Void, Never>?

    init(settings: AppSettings, makeStore: @escaping MakeStore, makePlugin: @escaping MakePlugin) {
        self.settings = settings
        self.makeStore = makeStore
        self.makePlugin = makePlugin
    }

    var isDemo: Bool {
        get { settings.isDemo }
        set {
            settings.isDemo = newValue
            start()
        }
    }

    private var store: any CredentialStore { makeStore(settings.plugin) }

    var plugin: PluginKind {
        get { settings.plugin }
        set {
            guard newValue != settings.plugin else { return }
            settings.plugin = newValue
            credentials = nil
            start()
        }
    }

    /// The certificate the user has to confirm before the app can connect.
    var fingerprintToConfirm: String? {
        guard case .untrustedCertificate(let fingerprint) = monitor?.error else { return nil }
        return fingerprint
    }

    /// Demo mode doesn't touch the Keychain.
    func start() {
        if !settings.isDemo { access { credentials = try store.load() } }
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
        if values == credentials?.values { new.confirmedFingerprint = credentials?.confirmedFingerprint }
        guard makePlugin(plugin, new) != nil else { return false }
        return save(new)
    }

    func confirmCertificate(_ fingerprint: String) {
        guard var new = credentials else { return }
        new.confirmedFingerprint = fingerprint
        _ = save(new)
    }

    func removeConnection() {
        guard access({ try store.delete() }) else { return }
        credentials = nil
        restart()
    }

    func applyScale() {
        guard let monitor, !monitor.isDemo else { return }
        monitor.manualScale = settings.scale
    }

    private func save(_ new: Credentials) -> Bool {
        guard access({ try store.save(new) }) else { return false }
        credentials = new
        restart()
        return true
    }

    private func restart() {
        stop()
        if settings.isDemo {
            monitor = try? TrafficMonitor.demo()
        } else if let credentials, let plugin = makePlugin(settings.plugin, credentials) {
            monitor = TrafficMonitor(plugin: plugin, manualScale: settings.scale, isDemo: false)
        }
        guard let monitor else { return }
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
extension AppSession {
    /// Shows a monitor without polling it, for screenshots.
    func show(_ monitor: TrafficMonitor, credentials: Credentials?) {
        stop()
        self.monitor = monitor
        self.credentials = credentials
    }
}
#endif
