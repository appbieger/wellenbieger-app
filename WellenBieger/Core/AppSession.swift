import Foundation
import Observation

/// Runs all connections, or the demo (ADR 0017).
@MainActor
@Observable
final class AppSession {
    /// The store for the credentials of the connection with an ID.
    typealias MakeStore = @MainActor (String) -> any CredentialStore

    /// A running connection as the popover and the menu bar show it.
    struct Chart: Identifiable {
        let id: String
        let name: String
        let monitor: TrafficMonitor
        let isInMenuBar: Bool
    }

    let settings: AppSettings
    private(set) var connections: [ConnectionController] = []
    /// The Keychain refused to read the connection from before ADR 0017.
    private(set) var keychainFailed = false

    private let makeStore: MakeStore
    private let makePlugin: ConnectionController.MakePlugin
    private var demo: [Chart] = []
    private var demoPolling: [Task<Void, Never>] = []

    init(
        settings: AppSettings, makeStore: @escaping MakeStore, makePlugin: @escaping ConnectionController.MakePlugin
    ) {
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

    /// Everything that runs. Empty until the app is set up.
    var charts: [Chart] {
        if settings.isDemo { return demo }
        return connections.compactMap { connection in
            connection.monitor.map {
                Chart(
                    id: connection.id, name: connection.settings.name, monitor: $0,
                    isInMenuBar: connection.settings.isInMenuBar)
            }
        }
    }

    /// Demo mode doesn't touch the Keychain.
    func start() {
        stop()
        if settings.isDemo {
            startDemo()
        } else {
            load()
            for connection in connections { connection.start() }
        }
    }

    func stop() {
        for connection in connections { connection.stop() }
        for task in demoPolling { task.cancel() }
        demoPolling = []
        demo = []
    }

    /// Adds a connection without a sign-in. Returns `nil` while the former connection can't be read, because a new list
    /// would hide it.
    func add(_ plugin: PluginKind) -> ConnectionController? {
        load()
        guard settings.connections != nil else { return nil }
        let connection = controller(ConnectionSettings(
            id: UUID().uuidString, plugin: plugin, name: freeName(for: plugin)))
        connections.append(connection)
        save()
        return connection
    }

    /// Deletes the connection and its credentials, unless the Keychain refuses.
    func remove(_ connection: ConnectionController) {
        guard connection.delete() else { return }
        connections.removeAll { $0.id == connection.id }
        save()
    }

    func move(from offsets: IndexSet, to offset: Int) {
        // Without SwiftUI's own `move`, which this file doesn't import.
        let moved = offsets.map { connections[$0] }
        let before = connections[..<offset].filter { item in !moved.contains { $0.id == item.id } }
        let after = connections[offset...].filter { item in !moved.contains { $0.id == item.id } }
        connections = before + moved + after
        save()
    }

    /// Builds the list once. Takes over the connections from before ADR 0017 first.
    private func load() {
        guard connections.isEmpty else { return }
        if settings.connections == nil {
            do {
                let former = try PluginKind.allCases.filter { try makeStore($0.rawValue).load() != nil }
                settings.adopt(former)
                keychainFailed = false
            } catch {
                keychainFailed = true
            }
        }
        connections = settings.connections?.map(controller) ?? []
    }

    private func controller(_ settings: ConnectionSettings) -> ConnectionController {
        ConnectionController(
            settings: settings, store: makeStore(settings.id), makePlugin: makePlugin,
            settingsChanged: { [weak self] in self?.save() })
    }

    private func save() {
        settings.connections = connections.map(\.settings)
    }

    private func freeName(for plugin: PluginKind) -> String {
        let taken = Set(connections.map(\.settings.name))
        if !taken.contains(plugin.name) { return plugin.name }
        return (2...).lazy.map { "\(plugin.name) \($0)" }.first { !taken.contains($0) } ?? plugin.name
    }

    private func startDemo() {
        let monitors: [(PluginKind, () throws -> TrafficMonitor)] = [
            (.unifi, { try .demo() }), (.fritzbox, { try .fritzBoxDemo() }),
        ]
        demo = monitors.compactMap { plugin, make in
            (try? make()).map { Chart(id: plugin.rawValue, name: plugin.name, monitor: $0, isInMenuBar: true) }
        }
        demoPolling = demo.map { chart in Task { await chart.monitor.run() } }
    }
}

#if DEBUG
extension AppSession {
    /// Shows connections without starting them, for screenshots.
    func show(demo: [Chart]) {
        stop()
        self.demo = demo
    }
}
#endif
