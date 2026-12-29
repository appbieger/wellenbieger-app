import Foundation
import Observation

/// Runs all connections (ADR 0017).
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
        let isDemo: Bool
        let plugin: PluginKind
        var label: String?
    }

    let settings: AppSettings
    private(set) var connections: [ConnectionController] = []
    /// A connection the settings open next in its sheet, asked for by the popover.
    struct EditRequest: Equatable {
        let id: String
        /// Opens the sheet with the manual bandwidth.
        var editsScale = false
    }

    var connectionToEdit: EditRequest?
    /// A new connection the settings open next in its sheet, asked for by the popover.
    var pluginToAdd: PluginKind?
    /// The app never ran before and found nothing to take over.
    private(set) var isFirstStart = false
    /// The Keychain refused to read the connection from before ADR 0017.
    private(set) var keychainFailed = false

    private let makeStore: MakeStore
    private let makePlugin: ConnectionController.MakePlugin

    init(
        settings: AppSettings, makeStore: @escaping MakeStore, makePlugin: @escaping ConnectionController.MakePlugin
    ) {
        self.settings = settings
        self.makeStore = makeStore
        self.makePlugin = makePlugin
    }

    /// The Keychain refused to read the credentials, so connections are missing from `charts`.
    var isMissingCredentials: Bool { keychainFailed || connections.contains(where: \.keychainFailed) }

    /// Everything that runs. Empty until the app is set up.
    var charts: [Chart] {
        connections.compactMap { connection in
            connection.monitor.map {
                Chart(
                    id: connection.id, name: connection.settings.name, monitor: $0,
                    isInMenuBar: connection.settings.isInMenuBar, isDemo: connection.settings.plugin == .demo,
                    plugin: connection.settings.plugin, label: connection.settings.menuBarLabel)
            }
        }
    }

    func start() {
        stop()
        let isNew = settings.connections == nil
        load()
        isFirstStart = isNew && settings.connections == []
        for connection in connections { connection.start() }
    }

    func stop() {
        for connection in connections { connection.stop() }
    }

    /// Adds a connection, which starts if it needs no sign-in. Returns `nil` while the former connection can't be read, because a new list
    /// would hide it.
    func add(_ plugin: PluginKind) -> ConnectionController? {
        load()
        guard settings.connections != nil else { return nil }
        var new = ConnectionSettings(id: UUID().uuidString, plugin: plugin, name: freeName(for: plugin))
        // Without a value from the user, such a router would never get a graph.
        if !plugin.reportsBandwidth { new.isScaleManual = true }
        let connection = controller(new)
        connections.append(connection)
        save()
        if !plugin.needsSignIn { connection.start() }
        return connection
    }

    /// Deletes the connection and its credentials, unless the Keychain refuses.
    func remove(_ connection: ConnectionController) {
        guard connection.delete() else { return }
        connections.removeAll { $0.id == connection.id }
        save()
    }

    /// Deletes every connection with its credentials and confirmed certificates, so the app starts as on the first launch.
    /// Returns `false` if the Keychain refused to delete one of them, which then stays.
    func reset() -> Bool {
        for connection in connections { remove(connection) }
        return connections.isEmpty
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
                let former = try PluginKind.allCases.filter { try $0.needsSignIn && makeStore($0.rawValue).load() != nil }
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
}
