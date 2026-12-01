import SwiftUI

@main
struct WellenBiegerApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            PopoverView(session: delegate.session, menu: delegate.menu)
        } label: {
            MenuBarLabel(session: delegate.session, menu: delegate.menu)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(session: delegate.session)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let menu = AppMenu()
    let session: AppSession = {
        #if DEBUG
        if ScreenshotMode.screen != nil { return ScreenshotMode.makeSession() }
        #endif
        return AppSession(
            settings: AppSettings(),
            store: KeychainStore(service: "com.appbieger.WellenBieger", account: UniFiPlugin.id),
            makePlugin: { UniFiPlugin(credentials: $0) })
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.handleRightClicks()
        #if DEBUG
        if ScreenshotMode.screen != nil { return ScreenshotMode.apply(to: session) }
        #endif
        // Unit tests run inside the app and must not use the developer's own connection.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil { session.start() }
    }
}
