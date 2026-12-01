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

    private static let fritzboxCredentials = Credentials(
        values: ["address": "fritz.box"])
    private static let credentials = Credentials(values: ["address": "console.example", "apiKey": "0123456789abcdef"])

    /// A session that never touches the user's settings, Keychain, or network.
    static func makeSession() -> AppSession {
        let suite = "ScreenshotMode"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let settings = AppSettings(defaults: defaults)
        settings.downloadMegabits = 250
        settings.uploadMegabits = 40
        if screen == "fritzbox" { settings.plugin = .fritzbox }
        return AppSession(settings: settings, makeStore: { _ in EmptyStore() }, makePlugin: { _, _ in nil })
    }

    static func apply(to session: AppSession) {
        switch ProcessInfo.processInfo.environment["WB_APPEARANCE"] {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: break
        }
        hideTextCursor()
        Task {
            let monitor = try await recordedMonitor()
            switch screen {
            case "popover", "menu":
                session.show(monitor, credentials: nil)
            case "settings":
                session.show(monitor, credentials: credentials)
            case "fritzbox":
                session.show(monitor, credentials: fritzboxCredentials)
            case "certificate":
                let fingerprint = Array(repeating: "AB:CD:EF:12", count: 8).joined(separator: ":")
                monitor.freeze(state: .unreachable, error: .untrustedCertificate(fingerprint: fingerprint))
                session.show(monitor, credentials: credentials)
            case "no-connection":
                monitor.freeze(state: .unreachable, error: .unreachable)
                session.show(monitor, credentials: credentials)
            case "sign-in-failed":
                monitor.freeze(state: .unauthorized, error: .unauthorized)
                session.show(monitor, credentials: credentials)
            default:
                break
            }
        }
    }

    /// The recording of the demo, at fixed times.
    private static func recordedMonitor() async throws -> TrafficMonitor {
        let monitor = try TrafficMonitor.demo(isDemo: screen == "popover" || screen == "menu")
        var window = SampleWindow()
        for second in 0...26 {
            _ = await monitor.poll()
            guard let sample = monitor.window.samples.last else { continue }
            window.append(Sample(
                date: Date(timeIntervalSinceReferenceDate: Double(second)), download: sample.download,
                upload: sample.upload))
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
