import Foundation
import Testing
@testable import WellenBieger

/// Runs the UniFi plugin against a real console (ADR 0012). Run it with `scripts/test-unifi-device.sh`.
/// The output contains no addresses, keys, or fingerprints.
@Suite(.serialized, .enabled(if: Device.unifi != nil, "Set UNIFI_HOST and UNIFI_API_KEY."))
struct UniFiDeviceTests {
    private let device: Device

    init() throws {
        device = try #require(Device.unifi)
    }

    @Test func certificateNeedsConfirmation() async throws {
        for fingerprint in [nil, "00"] {
            let plugin = try plugin(fingerprint: fingerprint)
            let error = await #expect(throws: PluginError.self) {
                try await plugin.signIn()
            }
            guard case .untrustedCertificate(device.fingerprint, _) = error else {
                Issue.record("The certificate wasn't rejected.")
                return
            }
        }
    }

    @Test func signInFindsTheMainWAN() async throws {
        let connection = Connection(id: UUID(), pluginID: UniFiPlugin.id, tree: try await plugin().signIn())
        #expect(connection.automaticStream?.pointOfView == .internetLine)
    }

    @Test func readingsGiveSamples() async throws {
        let plugin = try plugin()
        let streamID = try await wan(plugin)
        var calculator = RateCalculator(pointOfView: .internetLine)
        var samples = 0
        for _ in 0..<5 {
            if calculator.sample(for: try await plugin.reading(of: streamID)) != nil { samples += 1 }
            try await Task.sleep(for: .seconds(1))
        }
        #expect(samples == 5)
    }

    @Test func invalidKeyIsUnauthorized() async throws {
        let plugin = try plugin(apiKey: "invalid")
        await #expect(throws: PluginError.unauthorized) { try await plugin.signIn() }
    }

    /// Not a test of correctness: it prints how often the console updates its values and when it pauses.
    @Test func measureUpdateRate() async throws {
        let plugin = try plugin()
        let streamID = try await wan(plugin)
        var calculator = RateCalculator(pointOfView: .internetLine)
        var pauses = PauseLog("console")
        var durations: [TimeInterval] = []
        var failures = 0
        let start = Date.now
        while Date.now.timeIntervalSince(start) < device.seconds {
            do {
                let before = Date.now
                let reading = try await plugin.reading(of: streamID)
                durations.append(Date.now.timeIntervalSince(before))
                // A new calculator each time, because the app's own drops repeated values.
                calculator = RateCalculator(pointOfView: .internetLine)
                if let sample = calculator.sample(for: reading) {
                    pauses.add(sample, at: Date.now.timeIntervalSince(start))
                }
            } catch where error.connectionState == .unauthorized {
                // More requests could lock the sender out.
                throw error
            } catch {
                failures += 1
            }
            try await Task.sleep(for: .milliseconds(500))
        }
        let sorted = durations.sorted()
        try #require(!sorted.isEmpty)
        print("MEASURE readings: \(sorted.count), failures: \(failures), "
            + String(format: "median request time: %.2f s", sorted[sorted.count / 2]))
        for line in pauses.summary(at: Date.now.timeIntervalSince(start)) { print("MEASURE \(line)") }
    }

    private func wan(_ plugin: UniFiPlugin) async throws -> String {
        try #require(try await plugin.signIn().flatMap(\.streams).first).id
    }

    private func plugin(apiKey: String? = nil) throws -> UniFiPlugin {
        try plugin(fingerprint: device.fingerprint, apiKey: apiKey)
    }

    private func plugin(fingerprint: String?, apiKey: String? = nil) throws -> UniFiPlugin {
        try #require(UniFiPlugin(credentials: Credentials(
            values: ["address": device.address, "apiKey": apiKey ?? device.apiKey],
            confirmedFingerprint: fingerprint)))
    }
}

/// When a source stood still for more than three seconds.
struct PauseLog {
    private let name: String
    private var last: (download: Double, upload: Double, changed: TimeInterval)?
    private var pauses: [(from: TimeInterval, length: TimeInterval)] = []
    private var changes = 0

    init(_ name: String) { self.name = name }

    mutating func add(_ sample: Sample, at seconds: TimeInterval) {
        guard let last else {
            self.last = (sample.download, sample.upload, seconds)
            return
        }
        guard (last.download, last.upload) != (sample.download, sample.upload) else { return }
        changes += 1
        note(last.changed, until: seconds)
        self.last = (sample.download, sample.upload, seconds)
    }

    func summary(at end: TimeInterval) -> [String] {
        var log = self
        if let last { log.note(last.changed, until: end) }
        let total = log.pauses.map(\.length).reduce(0, +)
        return log.pauses.map { String(format: "%@ stood still from %.0f s for %.0f s", name, $0.from, $0.length) }
            + [String(format: "%@: %d changes, %.0f of %.0f s in pauses", name, changes, total, end)]
    }

    private mutating func note(_ from: TimeInterval, until seconds: TimeInterval) {
        if seconds - from > 3 { pauses.append((from, seconds - from)) }
    }
}

struct PauseLogTests {
    @Test func notesOnlyLongPauses() {
        var log = PauseLog("source")
        for (second, value) in [(0.0, 1.0), (2, 2), (3, 2), (9, 3), (10, 4)] {
            log.add(Sample(date: .now, download: value, upload: 0), at: second)
        }
        #expect(log.summary(at: 15) == [
            "source stood still from 2 s for 7 s", "source stood still from 10 s for 5 s",
            "source: 3 changes, 12 of 15 s in pauses",
        ])
    }
}

private struct Device {
    let address: String
    let apiKey: String
    let fingerprint: String
    let seconds: TimeInterval

    /// `nil` without a device, and always in GitHub Actions.
    static let unifi: Device? = {
        let environment = ProcessInfo.processInfo.environment
        guard environment["GITHUB_ACTIONS"] == nil, let address = environment["UNIFI_HOST"],
            let apiKey = environment["UNIFI_API_KEY"], let fingerprint = environment["UNIFI_FINGERPRINT"]
        else { return nil }
        return Device(
            address: address, apiKey: apiKey, fingerprint: fingerprint,
            seconds: environment["UNIFI_SECONDS"].flatMap(TimeInterval.init) ?? 60)
    }()
}
