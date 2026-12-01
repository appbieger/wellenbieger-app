import Foundation
import Observation

/// Settings that aren't secret. Credentials live in the Keychain.
@MainActor
@Observable
final class AppSettings {
    private enum Key {
        static let isDemo = "isDemo"
        static let plugin = "plugin"
        static let download = "scaleDownload"
        static let upload = "scaleUpload"
    }

    private let defaults: UserDefaults

    var isDemo: Bool { didSet { defaults.set(isDemo, forKey: Key.isDemo) } }
    var plugin: PluginKind { didSet { defaults.set(plugin.rawValue, forKey: Key.plugin) } }
    /// What the line can carry, in Mbit/s. `nil` if the user didn't set it.
    var downloadMegabits: Double? { didSet { defaults.set(downloadMegabits, forKey: Key.download) } }
    var uploadMegabits: Double? { didSet { defaults.set(uploadMegabits, forKey: Key.upload) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isDemo = defaults.bool(forKey: Key.isDemo)
        plugin = defaults.string(forKey: Key.plugin).flatMap(PluginKind.init) ?? .unifi
        downloadMegabits = defaults.object(forKey: Key.download) as? Double
        uploadMegabits = defaults.object(forKey: Key.upload) as? Double
    }

    /// The manual scale, or `nil` unless both directions have a valid value.
    var scale: Bandwidth? {
        guard let downloadMegabits, let uploadMegabits else { return nil }
        return Bandwidth(download: downloadMegabits * 1_000_000, upload: uploadMegabits * 1_000_000)
    }
}
