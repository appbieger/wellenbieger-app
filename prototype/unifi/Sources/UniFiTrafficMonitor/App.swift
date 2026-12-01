import SwiftUI
import AppKit

@main
struct UniFiTrafficMonitorApp: App {
    @StateObject private var model = TrafficModel()

    init() {
        // Nur Menüleiste, kein Dock-Icon
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environmentObject(model)
        } label: {
            Text(model.menuBarLabel)
                .monospacedDigit()
        }
        .menuBarExtraStyle(.window)
    }
}
