import Foundation
import Observation

/// What the app knows about a connection besides its credentials (ADR 0017).
struct ConnectionSettings: Codable, Equatable, Identifiable, Sendable {
    /// Also the account of the Keychain item with the credentials.
    let id: String
    let plugin: PluginKind
    var name: String
    /// What the line can carry, in Mbit/s. `nil` if the user didn't set it.
    var downloadMegabits: Double?
    var uploadMegabits: Double?
    var isInMenuBar = true
    /// Optional, so connections saved before it existed still decode.
    var usesManualScale: Bool?
    /// What the user typed to tell this connection apart in the menu bar.
    var shortLabel: String?

    /// More characters than this would push other items behind the notch.
    static let shortLabelLength = 4

    /// The short label as the menu bar shows it, or `nil` if there is none.
    var menuBarLabel: String? {
        let label = String((shortLabel ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.shortLabelLength))
        return label.isEmpty ? nil : label
    }

    /// Whether the user's values count instead of what the router reports.
    /// Defaults to manual for connections that already have a value.
    var isScaleManual: Bool {
        get { usesManualScale ?? (downloadMegabits != nil || uploadMegabits != nil) }
        set { usesManualScale = newValue }
    }

    /// The manual scale, or `nil` unless it's switched on and both directions have a valid value.
    var scale: Bandwidth? {
        guard isScaleManual, let downloadMegabits, let uploadMegabits else { return nil }
        return Bandwidth(download: downloadMegabits * 1_000_000, upload: uploadMegabits * 1_000_000)
    }
}

/// Settings that aren't secret. Credentials live in the Keychain.
@MainActor
@Observable
final class AppSettings {
    private enum Key {
        static let connections = "connections"
        // Before ADR 0017, there was one scale for the only connection. Before ADR 0018, the demo was a mode.
        static let download = "scaleDownload"
        static let upload = "scaleUpload"
        static let isDemo = "isDemo"
    }

    private let defaults: UserDefaults

    /// `nil` until the connection from before ADR 0017 was taken over.
    var connections: [ConnectionSettings]? {
        didSet { defaults.set(connections.flatMap { try? JSONEncoder().encode($0) }, forKey: Key.connections) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        connections = defaults.data(forKey: Key.connections).flatMap {
            try? JSONDecoder().decode([ConnectionSettings].self, from: $0)
        }
    }

    /// Takes over the connections from before ADR 0017, whose Keychain items stay where they are, and a running demo.
    func adopt(_ plugins: [PluginKind]) {
        // A FRITZ!Box reports its own bandwidth.
        let scaled = plugins.contains(.unifi) ? .unifi : plugins.first
        let adopted = plugins + (defaults.bool(forKey: Key.isDemo) ? [.demo] : [])
        defaults.removeObject(forKey: Key.isDemo)
        connections = adopted.map { plugin in
            var connection = ConnectionSettings(id: plugin.rawValue, plugin: plugin, name: plugin.name)
            if plugin == scaled {
                connection.downloadMegabits = defaults.object(forKey: Key.download) as? Double
                connection.uploadMegabits = defaults.object(forKey: Key.upload) as? Double
            }
            return connection
        }
    }
}
