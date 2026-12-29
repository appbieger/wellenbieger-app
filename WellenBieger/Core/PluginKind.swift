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

    /// Everything but the demo.
    static let routers = allCases.filter(\.needsSignIn)

    /// Whether there are credentials to enter and store.
    var needsSignIn: Bool { !signInFields.isEmpty }

    /// Whether the router can tell what its line carries. The UniFi API has no such value.
    var reportsBandwidth: Bool { self != .unifi }

    /// Why the plugin can't use the sign-in values.
    var invalidHelp: LocalizedStringKey {
        self == .unifi ? "settings.invalid.unifi" : "settings.invalid.fritzbox"
    }

    var help: LocalizedStringKey {
        switch self {
        case .unifi: "settings.connection.help.unifi"
        case .fritzbox: "settings.connection.help.fritzbox"
        case .demo: "settings.connection.help.demo"
        }
    }

    /// The device's own web interface, or `nil` if it has none.
    func webInterface(_ values: [String: String]) -> URL? {
        switch self {
        case .unifi: UniFiPlugin.webInterface(signIn: values)
        case .fritzbox: FritzBoxPlugin.webInterface(signIn: values)
        case .demo: DemoPlugin.webInterface(signIn: values)
        }
    }

    /// What went wrong and what to do next, or `nil` if there's nothing to do (ADR 0013).
    func help(for error: PluginError) -> LocalizedStringResource? {
        switch (self, error) {
        case (_, .cancelled), (_, .untrustedCertificate): nil
        // A box that transmits no status information over UPnP looks like one that isn't there.
        case (.fritzbox, .unreachable), (.fritzbox, .unexpectedResponse), (.fritzbox, .noThroughput): "error.fritzbox.upnp"
        case (_, .hostNotFound): "error.hostNotFound"
        case (_, .offline): "error.offline"
        case (_, .unreachable): "error.unreachable"
        case (_, .insecureConnection): "error.insecureConnection"
        case (_, .unauthorized): "error.unauthorized"
        case (_, .forbidden): "error.forbidden"
        case (_, .deviceBusy), (_, .rateLimited): "error.deviceBusy"
        case (_, .unexpectedResponse): "error.unexpectedResponse"
        case (_, .noThroughput): "error.noThroughput"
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
