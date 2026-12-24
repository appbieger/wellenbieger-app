import Foundation
import Testing
@testable import WellenBieger

/// Runs the FRITZ!Box plugin against a real box (ADR 0012). Run it with `scripts/test-fritzbox-device.sh`.
/// The output contains no addresses or fingerprints.
@Suite(.serialized, .enabled(if: Box.current != nil, "Set FRITZBOX_HOST."))
struct FritzBoxDeviceTests {
    private let box: Box

    init() throws {
        box = try #require(Box.current)
    }

    @Test func certificateNeedsConfirmation() async throws {
        for fingerprint in [nil, "00"] {
            let plugin = try plugin(fingerprint: fingerprint)
            let error = await #expect(throws: PluginError.self) {
                try await plugin.signIn()
            }
            guard case .untrustedCertificate(box.fingerprint, _) = error else {
                Issue.record("The certificate wasn't rejected.")
                return
            }
        }
    }

    @Test func signInFindsTheLineAndItsBandwidth() async throws {
        let stream = try #require(try await plugin(fingerprint: box.fingerprint).signIn().flatMap(\.streams).first)
        #expect(stream.pointOfView == .internetLine)
        #expect(stream.bandwidth != nil)
    }

    /// Runs the whole monitor, as the app does.
    @Test @MainActor func monitorStaysLive() async throws {
        let monitor = TrafficMonitor(
            plugin: try plugin(fingerprint: box.fingerprint), manualScale: nil)
        var notLive = 0
        for _ in 0..<80 {
            let pause = await monitor.poll()
            if !monitor.window.samples.isEmpty, !monitor.isLive { notLive += 1 }
            try await Task.sleep(for: pause)
        }
        #expect(monitor.window.samples.count >= 4)
        #expect(notLive == 0)
    }

    /// Not a test of correctness: it prints how often the box updates its counters.
    @Test func measureUpdateRate() async throws {
        let plugin = try plugin(fingerprint: box.fingerprint)
        let streamID = try #require(try await plugin.signIn().flatMap(\.streams).first).id
        var calculator = RateCalculator(pointOfView: .internetLine)
        var times: [TimeInterval] = []
        var requests = 0
        var failures = 0
        let start = Date.now
        while Date.now.timeIntervalSince(start) < box.seconds {
            do {
                let reading = try await plugin.reading(of: streamID)
                requests += 1
                if calculator.sample(for: reading) != nil { times.append(reading.date.timeIntervalSince(start)) }
            } catch {
                failures += 1
            }
            try await Task.sleep(for: FritzBoxPlugin.pollInterval)
        }
        let gaps = zip(times, times.dropFirst()).map { $1 - $0 }
        try #require(!gaps.isEmpty)
        print("MEASURE requests: \(requests), failures: \(failures), samples: \(times.count), "
            + String(
                format: "every %.2f s on average (%.2f to %.2f)", gaps.reduce(0, +) / Double(gaps.count), gaps.min()!,
                gaps.max()!))
    }

    private func plugin(fingerprint: String?) throws -> FritzBoxPlugin {
        try #require(FritzBoxPlugin(credentials: Credentials(
            values: ["address": box.address], confirmedFingerprint: fingerprint)))
    }
}

private struct Box {
    let address: String
    let fingerprint: String
    let seconds: TimeInterval

    /// `nil` without a box, and always in GitHub Actions.
    static let current: Box? = {
        let environment = ProcessInfo.processInfo.environment
        guard environment["GITHUB_ACTIONS"] == nil, let address = environment["FRITZBOX_HOST"],
            let fingerprint = environment["FRITZBOX_FINGERPRINT"]
        else { return nil }
        return Box(
            address: address, fingerprint: fingerprint,
            seconds: environment["FRITZBOX_SECONDS"].flatMap(TimeInterval.init) ?? 60)
    }()
}
