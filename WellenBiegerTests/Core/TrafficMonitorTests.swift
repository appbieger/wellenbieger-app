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
        #expect(monitor.scale == Bandwidth(download: 1_500_000, upload: 1_000_000))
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

    init() {}
    init?(signIn values: [String: String], transport: @escaping Transport) { self.init() }

    static func reading(second: TimeInterval, received: Double = 1) -> Result<Reading, PluginError> {
        .success(Reading(
            date: Date(timeIntervalSinceReferenceDate: second), value: .rate(received: received, transmitted: 2)))
    }

    func signIn() async throws(PluginError) -> [StreamNode] {
        [.stream(WellenBieger.Stream(
            id: "line", name: "Line", pointOfView: .internetLine, bandwidth: Bandwidth(download: 100, upload: 40)))]
    }

    func reading(of streamID: WellenBieger.Stream.ID) async throws(PluginError) -> Reading {
        try result.withLock { $0 }.get()
    }
}
