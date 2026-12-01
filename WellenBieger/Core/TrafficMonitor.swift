import Foundation
import Observation

/// Polls the stream of one connection and keeps its latest samples.
@MainActor
@Observable
final class TrafficMonitor {
    private(set) var connection: Connection
    private(set) var window = SampleWindow()
    /// Why the last poll failed, or `nil` if it succeeded.
    private(set) var error: PluginError?
    /// What the user set for the line.
    var manualScale: Bandwidth?
    let isDemo: Bool

    private let plugin: any Plugin
    private var calculator: RateCalculator?

    init<P: Plugin>(plugin: P, manualScale: Bandwidth?, isDemo: Bool) {
        self.plugin = plugin
        self.manualScale = manualScale
        self.isDemo = isDemo
        connection = Connection(id: UUID(), pluginID: P.id)
    }

    /// `nil` if neither the user nor the router says what the line can carry.
    var scale: Bandwidth? {
        Bandwidth.scale(manual: manualScale, router: connection.automaticStream?.bandwidth)
    }

    /// The current traffic, or `nil` without a connection.
    var current: Sample? {
        connection.state == .connected ? window.samples.last : nil
    }

    /// Polls once per second until the task is cancelled.
    func run() async {
        while !Task.isCancelled {
            let pause = await poll()
            try? await Task.sleep(for: pause)
        }
    }

    /// Reads the stream once. Returns how long to wait before the next time.
    func poll() async -> Duration {
        let regularPause = Duration.seconds(1)
        do throws(PluginError) {
            if connection.tree.isEmpty { connection.tree = try await plugin.signIn() }
            guard let stream = connection.automaticStream else { return regularPause }
            let reading = try await plugin.reading(of: stream.id)
            connection.state = .connected
            self.error = nil
            var calculator = calculator ?? RateCalculator(pointOfView: stream.pointOfView)
            if let sample = calculator.sample(for: reading) { window.append(sample) }
            self.calculator = calculator
            return regularPause
        } catch {
            if let state = error.connectionState {
                connection.state = state
                self.error = error
            }
            switch error {
            case .rateLimited(let seconds?): return max(regularPause, .seconds(min(seconds, 60)))
            // The key doesn't become valid by itself, and many failed attempts could lock the user out.
            case .unauthorized, .forbidden: return .seconds(30)
            default: return regularPause
            }
        }
    }
}

#if DEBUG
extension TrafficMonitor {
    /// Replaces the samples and the state, for screenshots.
    func freeze(_ window: SampleWindow) {
        self.window = window
    }

    func freeze(state: Connection.State, error: PluginError) {
        connection.state = state
        self.error = error
    }
}
#endif
