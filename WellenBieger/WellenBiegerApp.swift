import SwiftUI

@main
struct WellenBiegerApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            PopoverView(monitor: delegate.monitor, showMenu: delegate.menu.showAtMouse)
        } label: {
            MenuBarLabel(monitor: delegate.monitor)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let menu = AppMenu()
    /// Demo mode only, until the settings can hold a connection.
    let monitor: TrafficMonitor = {
        do { return try .demo() } catch { fatalError("The recording in the app bundle is damaged: \(error)") }
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu.handleRightClicks()
        Task { await monitor.run() }
    }
}
