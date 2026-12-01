import SwiftUI

/// The plugins the user can choose from.
enum PluginKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case unifi
    case fritzbox

    var id: Self { self }

    /// Not translated: product names.
    var name: String {
        switch self {
        case .unifi: "UniFi"
        case .fritzbox: "FRITZ!Box"
        }
    }

    var signInFields: [SignInField] {
        switch self {
        case .unifi: UniFiPlugin.signInFields
        case .fritzbox: FritzBoxPlugin.signInFields
        }
    }

    var help: LocalizedStringKey {
        switch self {
        case .unifi: "settings.connection.help.unifi"
        case .fritzbox: "settings.connection.help.fritzbox"
        }
    }

    func makePlugin(_ credentials: Credentials) -> (any Plugin)? {
        switch self {
        case .unifi: UniFiPlugin(credentials: credentials)
        case .fritzbox: FritzBoxPlugin(credentials: credentials)
        }
    }
}
