import Foundation
import os
import Testing
@testable import WellenBieger

@MainActor
struct TrafficMonitorTests {
    @Test func demoConnectsAndDeliversSamples() async throws {
        let monitor = try TrafficMonitor.demo()
        #expect(monitor.connection.state == nil)
        #expect(monitor.current == nil)

        _ = await monitor.poll()
        _ = await monitor.poll()

        #expect(monitor.isDemo)
        #expect(monitor.connection.state == .connected)
        #expect(monitor.window.samples.count == 2)
        #expect(monitor.current == monitor.window.samples.last)
        #expect(monitor.scale == Bandwidth(download: 25_000_000, upload: 25_000_000))
    }

    @Test func lostConnectionKeepsSamplesButHasNoCurrentTraffic() async {
        let plugin = StubPlugin()
        let monitor = TrafficMonitor(plugin: plugin, manualScale: nil, isDemo: false)
        _ = await monitor.poll()
        #expect(monitor.current?.download == 8)

        plugin.result.withLock { $0 = .failure(.unreachable) }
        _ = await monitor.poll()
        #expect(monitor.connection.state == .unreachable)
        #expect(monitor.current == nil)
        #expect(monitor.window.samples.count == 1)

        plugin.result.withLock { $0 = .failure(.unauthorized) }
        _ = await monitor.poll()
        #expect(monitor.connection.state == .unauthorized)

        plugin.result.withLock { $0 = StubPlugin.reading(second: 2) }
        _ = await monitor.poll()
        #expect(monitor.connection.state == .connected)
        #expect(monitor.window.samples.count == 2)
    }

    @Test func repeatedValuesAreStaleAndRecover() async {
        let plugin = StubPlugin()
        let monitor = TrafficMonitor(plugin: plugin, manualScale: nil, isDemo: false)
        func poll(_ second: TimeInterval, received: Double = 1) async {
            plugin.result.withLock { $0 = StubPlugin.reading(second: second, received: received) }
            _ = await monitor.poll()
        }
        for second in 1...8 { await poll(Double(second)) }
        #expect(monitor.isLive)
        #expect(monitor.current != nil)

        await poll(9)
        #expect(monitor.isStale)
        #expect(monitor.current == nil)
        #expect(monitor.connection.state == .connected)

        await poll(10, received: 2)
        #expect(monitor.isLive)
        #expect(monitor.current?.download == 16)

        plugin.result.withLock { $0 = .failure(.unreachable) }
        _ = await monitor.poll()
        #expect(!monitor.isLive)
        #expect(!monitor.isStale)
    }

    @Test func repeatedCountersAreStaleOnlyAfterSevenSeconds() async {
        let plugin = StubPlugin()
        let monitor = TrafficMonitor(plugin: plugin, manualScale: nil, isDemo: false)
        func poll(_ second: TimeInterval, _ received: UInt64) async {
            plugin.result.withLock {
                $0 = .success(Reading(
                    date: Date(timeIntervalSinceReferenceDate: second), value: .counter(received: received, transmitted: 1)))
            }
            _ = await monitor.poll()
        }
        await poll(0, 1_000)
        await poll(3, 4_000)
        #expect(monitor.current?.download == 8_000)
        // A device that counts every three seconds repeats its values in between.
        await poll(5.9, 4_000)
        #expect(monitor.isLive)
        await poll(10.1, 4_000)
        #expect(monitor.isStale)
    }

    @Test func looksForTheDeviceAgainAfterAnUnexpectedResponse() async {
        let plugin = StubPlugin()
        let monitor = TrafficMonitor(plugin: plugin, manualScale: nil, isDemo: false)
        _ = await monitor.poll()
        #expect(plugin.signIns.withLock { $0 } == 1)
        plugin.result.withLock { $0 = .failure(.unreachable) }
        _ = await monitor.poll()
        plugin.result.withLock { $0 = .failure(.unexpectedResponse) }
        _ = await monitor.poll()
        #expect(plugin.signIns.withLock { $0 } == 1)
        _ = await monitor.poll()
        #expect(plugin.signIns.withLock { $0 } == 2)
    }

    @Test func frozenWindowIsLive() async {
        let monitor = TrafficMonitor(plugin: StubPlugin(), manualScale: nil, isDemo: false)
        _ = await monitor.poll()
        var window = SampleWindow()
        window.append(Sample(date: .distantPast, download: 1, upload: 1))
        monitor.freeze(window)
        #expect(monitor.isLive)
    }

    @Test func cancelledRequestKeepsTheState() async {
        let plugin = StubPlugin()
        let monitor = TrafficMonitor(plugin: plugin, manualScale: nil, isDemo: false)
        _ = await monitor.poll()
        plugin.result.withLock { $0 = .failure(.cancelled) }
        _ = await monitor.poll()
        #expect(monitor.connection.state == .connected)
    }

    @Test(arguments: [(nil, 1), (0, 1), (5, 5), (3_600, 60)] as [(TimeInterval?, Int)])
    func waitsWhenRateLimited(retryAfter: TimeInterval?, seconds: Int) async {
        let plugin = StubPlugin()
        plugin.result.withLock { $0 = .failure(.rateLimited(retryAfter: retryAfter)) }
        let monitor = TrafficMonitor(plugin: plugin, manualScale: nil, isDemo: false)
        #expect(await monitor.poll() == .seconds(seconds))
    }

    @Test(arguments: [(.unauthorized, 30), (.forbidden, 30), (.unreachable, 1), (.deviceBusy, 1)]
        as [(PluginError, Int)])
    func waitsLongerAfterARejectedKey(error: PluginError, seconds: Int) async {
        let plugin = StubPlugin()
        plugin.result.withLock { $0 = .failure(error) }
        let monitor = TrafficMonitor(plugin: plugin, manualScale: nil, isDemo: false)
        #expect(await monitor.poll() == .seconds(seconds))
    }

    @Test func scaleComesFromRouterWithoutManualValue() async {
        let monitor = TrafficMonitor(plugin: StubPlugin(), manualScale: nil, isDemo: false)
        #expect(monitor.scale == nil)
        _ = await monitor.poll()
        #expect(monitor.scale == Bandwidth(download: 100, upload: 40))
    }
}

private struct StubPlugin: Plugin {
    static let id = "stub"
    static let signInFields: [SignInField] = []

    let result = OSAllocatedUnfairLock<Result<Reading, PluginError>>(initialState: reading(second: 1))

    let signIns = OSAllocatedUnfairLock(initialState: 0)

    init() {}
    init?(signIn values: [String: String], transport: @escaping Transport) { self.init() }

    static func reading(second: TimeInterval, received: Double = 1) -> Result<Reading, PluginError> {
        .success(Reading(
            date: Date(timeIntervalSinceReferenceDate: second), value: .rate(received: received, transmitted: 2)))
    }

    func signIn() async throws(PluginError) -> [StreamNode] {
        signIns.withLock { $0 += 1 }
        return [.stream(WellenBieger.Stream(
            id: "line", name: "Line", pointOfView: .internetLine, bandwidth: Bandwidth(download: 100, upload: 40)))]
    }

    func reading(of streamID: WellenBieger.Stream.ID) async throws(PluginError) -> Reading {
        try result.withLock { $0 }.get()
    }
}
