import SwiftUI

/// The plugins the user can choose from.
enum PluginKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case unifi
    case fritzbox
    case demo

    var id: Self { self }

    /// Not translated: product names.
    var name: String {
        switch self {
        case .unifi: "UniFi"
        case .fritzbox: "FRITZ!Box"
        case .demo: "Demo"
        }
    }

    /// A symbol for the kind of device, because the makers' logos are their trademarks.
    var symbol: String {
        switch self {
        case .unifi: "server.rack"
        case .fritzbox: "wifi.router"
        case .demo: "play.rectangle"
        }
    }

    /// The tile behind the symbol, in the maker's typical color instead of its logo.
    var tint: Color {
        switch self {
        case .unifi: .blue
        // Not red, which stands for errors next to it.
        case .fritzbox: .purple
        case .demo: .gray
        }
    }

    var signInFields: [SignInField] {
        switch self {
        case .unifi: UniFiPlugin.signInFields
        case .fritzbox: FritzBoxPlugin.signInFields
        case .demo: DemoPlugin.signInFields
        }
    }

    /// Whether there are credentials to enter and store.
    var needsSignIn: Bool { !signInFields.isEmpty }

    var help: LocalizedStringKey {
        switch self {
        case .unifi: "settings.connection.help.unifi"
        case .fritzbox: "settings.connection.help.fritzbox"
        case .demo: "settings.connection.help.demo"
        }
    }

    func makePlugin(_ credentials: Credentials) -> (any Plugin)? {
        switch self {
        case .unifi: UniFiPlugin(credentials: credentials)
        case .fritzbox: FritzBoxPlugin(credentials: credentials)
        case .demo: DemoPlugin()
        }
    }
}
