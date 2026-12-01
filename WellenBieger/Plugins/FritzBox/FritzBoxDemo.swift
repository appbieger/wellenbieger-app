import Foundation

extension TrafficMonitor {
    /// Replays the recorded FRITZ!Box without a network connection (ADR 0012).
    static func fritzBoxDemo(bundle: Bundle = .main, isDemo: Bool = true) throws -> TrafficMonitor {
        guard let url = bundle.url(forResource: "fritzbox-recording", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let simulator = try Simulator(recording: Data(contentsOf: url))
        // The address never leaves the simulator.
        guard let plugin = FritzBoxPlugin(
            signIn: ["address": "demo.invalid"], transport: { try simulator.respond(to: $0) })
        else { throw CocoaError(.featureUnsupported) }
        // Fits the traffic of the recording. The recording has one response per value, and the box counts every three
        // seconds.
        return TrafficMonitor(
            plugin: plugin, manualScale: Bandwidth(download: 2_500_000, upload: 2_500_000), isDemo: isDemo,
            pollInterval: .seconds(3))
    }
}
