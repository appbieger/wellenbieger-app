import Foundation

/// A device that replays the recorded UniFi console, without a sign-in or a network connection (ADR 0018).
struct DemoPlugin: Plugin {
    static let id = "demo"
    static let signInFields: [SignInField] = []

    private let recorded: UniFiPlugin

    /// The transport isn't used: nothing leaves the simulator.
    init?(signIn values: [String: String] = [:], transport: @escaping Transport = { _ in throw URLError(.cancelled) }) {
        guard let url = Bundle.main.url(forResource: "unifi-recording", withExtension: "json"),
            let simulator = try? Simulator(recording: Data(contentsOf: url)),
            let recorded = UniFiPlugin(
                signIn: ["address": "demo.invalid", "apiKey": "demo"], transport: { try simulator.respond(to: $0) })
        else { return nil }
        self.recorded = recorded
    }

    func signIn() async throws(PluginError) -> [StreamNode] {
        try await recorded.signIn().flatMap(\.streams).map { stream in
            var stream = stream
            // Fits the traffic of the recording.
            stream.bandwidth = Bandwidth(download: 25_000_000, upload: 25_000_000)
            return .stream(stream)
        }
    }

    func reading(of streamID: Stream.ID) async throws(PluginError) -> Reading {
        try await recorded.reading(of: streamID)
    }
}
