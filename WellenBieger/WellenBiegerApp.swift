import SwiftUI

@main
struct WellenBiegerApp: App {
    var body: some Scene {
        MenuBarExtra("menuBar.title", systemImage: "waveform.path.ecg") {
            MenuContent()
        }
    }
}
