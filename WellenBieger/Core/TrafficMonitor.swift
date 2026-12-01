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
    let graphDelay: TimeInterval

    private let plugin: any Plugin
    private var calculator: RateCalculator?
    private let pollInterval: Duration
    private var lastReading: Reading?
    #if DEBUG
    private var frozenCalculator: RateCalculator?
    #endif
    /// A single skipped reading is not worth a message.
    private static let staleDelay: TimeInterval = 2

    init<P: Plugin>(plugin: P, manualScale: Bandwidth?, isDemo: Bool, pollInterval: Duration = P.pollInterval) {
        self.plugin = plugin
        self.manualScale = manualScale
        self.isDemo = isDemo
        self.pollInterval = pollInterval
        graphDelay = P.graphDelay
        connection = Connection(id: UUID(), pluginID: P.id)
    }

    /// `nil` if neither the user nor the router says what the line can carry.
    var scale: Bandwidth? {
        Bandwidth.scale(manual: manualScale, router: connection.automaticStream?.bandwidth)
    }

    /// The device answers, but its values haven't changed for too long to be current.
    var isStale: Bool {
        guard connection.state == .connected, let lastReading, let lastSample = window.samples.last else { return false }
        // Repeated rates give samples until the maximum gap, repeated counters give none at all.
        let delay = switch lastReading.value {
        case .rate: Self.staleDelay
        case .counter: Self.staleDelay + RateCalculator.maximumGap
        }
        return lastReading.date.timeIntervalSince(lastSample.date) > delay
    }

    /// Whether the app is connected and gets new values.
    var isLive: Bool { connection.state == .connected && !isStale }

    /// The current traffic, or `nil` without a connection or new values.
    var current: Sample? {
        isLive ? window.samples.last : nil
    }

    /// Polls until the task is cancelled.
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
            lastReading = reading
            self.error = nil
            var calculator = calculator ?? RateCalculator(pointOfView: stream.pointOfView)
            if let sample = calculator.sample(for: reading) { window.append(sample) }
            self.calculator = calculator
            return pollInterval
        } catch {
            if let state = error.connectionState {
                connection.state = state
                self.error = error
            }
            // The device may have been replaced, so the next poll looks for it again.
            if error == .unexpectedResponse || error == .noThroughput { connection.tree = [] }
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
    /// Polls as if it were the given time, for screenshots. A recording doesn't know when its values were read.
    func poll(at date: Date) async -> Sample? {
        _ = await poll()
        guard let lastReading, let pointOfView = connection.automaticStream?.pointOfView else { return nil }
        var calculator = frozenCalculator ?? RateCalculator(pointOfView: pointOfView)
        defer { frozenCalculator = calculator }
        return calculator.sample(for: Reading(date: date, value: lastReading.value))
    }

    /// Replaces the samples and the state, for screenshots.
    func freeze(_ window: SampleWindow) {
        self.window = window
        // The value doesn't matter: a rate at the time of the last sample isn't stale.
        lastReading = window.samples.last.map { Reading(date: $0.date, value: .rate(received: 0, transmitted: 0)) }
    }

    func freeze(state: Connection.State, error: PluginError) {
        connection.state = state
        self.error = error
    }
}
#endif
