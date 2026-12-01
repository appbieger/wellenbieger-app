#if DEBUG
import AppKit

/// Forces app states that only the UI tests use for the user guide. Not part of release builds.
///
/// The graph stands still, so that an unchanged screen gives an unchanged image.
@MainActor
enum ScreenshotMode {
    static let screen = ProcessInfo.processInfo.environment["WB_SCREEN"]

    /// The moment the graph shows, or `nil` outside of screenshots.
    static let end = screen == nil ? nil : Date(timeIntervalSinceReferenceDate: 25.5)

    static var settingsTab: SettingsTab? {
        switch screen {
        case nil, "not-set-up": nil
        case "general": .general
        default: .connections
        }
    }

    static var selectedConnection: String? { screen == "fritzbox" ? PluginKind.fritzbox.rawValue : nil }

    /// A session that never touches the user's settings, Keychain, or network.
    static func makeSession() -> AppSession {
        let suite = "ScreenshotMode"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let settings = AppSettings(defaults: defaults)
        settings.connections = []
        if screen != "not-set-up", screen != "popover", screen != "menu" {
            settings.connections = PluginKind.allCases.map {
                ConnectionSettings(
                    id: $0.rawValue, plugin: $0, name: $0.name, downloadMegabits: $0 == .unifi ? 250 : nil,
                    uploadMegabits: $0 == .unifi ? 40 : nil)
            }
        }
        return AppSession(settings: settings, makeStore: { _ in EmptyStore() }, makePlugin: { _, _ in nil })
    }

    static func apply(to session: AppSession) {
        switch ProcessInfo.processInfo.environment["WB_APPEARANCE"] {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: break
        }
        hideTextCursor()
        if screen != "not-set-up" { session.start() }
        Task {
            let unifi = try await recordedMonitor(.demo(isDemo: false), step: 1)
            let fritzBox = try await recordedMonitor(.fritzBoxDemo(isDemo: false), step: 3)
            switch screen {
            case "popover", "menu":
                session.settings.isDemo = true
                session.show(demo: [
                    .init(id: "unifi", name: PluginKind.unifi.name, monitor: unifi, isInMenuBar: true),
                    .init(id: "fritzbox", name: PluginKind.fritzbox.name, monitor: fritzBox, isInMenuBar: true),
                ])
                return
            case "certificate":
                let fingerprint = Array(repeating: "AB:CD:EF:12", count: 8).joined(separator: ":")
                unifi.freeze(state: .unreachable, error: .untrustedCertificate(fingerprint: fingerprint))
            case "no-connection":
                unifi.freeze(state: .unreachable, error: .unreachable)
            case "sign-in-failed":
                unifi.freeze(state: .unauthorized, error: .unauthorized)
            default:
                break
            }
            for connection in session.connections {
                switch connection.settings.plugin {
                case .unifi: connection.show(unifi, credentials: Credentials(
                    values: ["address": "console.example", "apiKey": "0123456789abcdef"]))
                case .fritzbox: connection.show(fritzBox, credentials: Credentials(values: ["address": "fritz.box"]))
                }
            }
        }
    }

    /// The recording of a demo, at fixed times.
    private static func recordedMonitor(_ monitor: TrafficMonitor, step: Int) async throws -> TrafficMonitor {
        var window = SampleWindow()
        for second in stride(from: 0, through: 27, by: step) {
            let date = Date(timeIntervalSinceReferenceDate: Double(second))
            guard let sample = await monitor.poll(at: date) else { continue }
            window.append(sample)
        }
        monitor.freeze(window)
        return monitor
    }

    /// A blinking cursor would change the image.
    private static func hideTextCursor() {
        NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(200))
                guard let window = NSApp.keyWindow, !(window is NSPanel) else { return }
                window.makeFirstResponder(nil)
            }
        }
    }

    private struct EmptyStore: CredentialStore {
        func load() -> Credentials? { nil }
        func save(_ credentials: Credentials) {}
        func delete() {}
    }
}
#endif
