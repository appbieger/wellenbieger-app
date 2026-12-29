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
            makeStore: { KeychainStore(service: "com.appbieger.WellenBieger", account: $0) },
            makePlugin: { $0.makePlugin($1) })
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.handleRightClicks()
        #if DEBUG
        if ScreenshotMode.screen != nil { return ScreenshotMode.apply(to: session) }
        #endif
        // Unit tests run inside the app and must not use the developer's own connection.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        session.start()
        // Without a Dock icon, a new user would see nothing but another symbol in the menu bar.
        if session.isFirstStart { menu.showSettings() }
    }

    /// Opening the running app again, for example in the Finder, shows the settings. Otherwise nothing would happen, and
    /// a user whose menu bar item is hidden behind the notch could reach neither the settings nor Quit.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        menu.showSettings()
        return false
    }
}
