import Foundation

extension TrafficMonitor {
    /// Replays the recorded UniFi console without a network connection (ADR 0012).
    static func demo(bundle: Bundle = .main, isDemo: Bool = true) throws -> TrafficMonitor {
        guard let url = bundle.url(forResource: "unifi-recording", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let simulator = try Simulator(recording: Data(contentsOf: url))
        // The sign-in values never leave the simulator.
        guard let plugin = UniFiPlugin(
            signIn: ["address": "demo.invalid", "apiKey": "demo"], transport: { try simulator.respond(to: $0) })
        else { throw CocoaError(.featureUnsupported) }
        // Fits the little traffic of the recording.
        return TrafficMonitor(
            plugin: plugin, manualScale: Bandwidth(download: 1_500_000, upload: 1_000_000), isDemo: isDemo)
    }
}
