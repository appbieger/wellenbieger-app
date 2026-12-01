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
            await #expect(throws: PluginError.untrustedCertificate(fingerprint: device.fingerprint)) {
                try await plugin.signIn()
            }
        }
    }

    @Test func signInFindsTheMainWAN() async throws {
        let connection = Connection(id: UUID(), pluginID: UniFiPlugin.id, tree: try await plugin().signIn())
        #expect(connection.automaticStream?.id == "wan")
    }

    @Test func readingsGiveSamples() async throws {
        let plugin = try plugin()
        var calculator = RateCalculator(pointOfView: .internetLine)
        var samples = 0
        for _ in 0..<5 {
            if calculator.sample(for: try await plugin.reading(of: "wan")) != nil { samples += 1 }
            try await Task.sleep(for: .seconds(1))
        }
        // The first counter reading gives no sample.
        #expect(samples >= 4)
    }

    @Test func invalidKeyIsUnauthorized() async throws {
        let plugin = try plugin(apiKey: "invalid")
        await #expect(throws: PluginError.unauthorized) { try await plugin.signIn() }
    }

    /// Not a test of correctness: it prints how often the console updates its values.
    @Test func measureUpdateRate() async throws {
        let plugin = try plugin()
        var changes = ChangeTimes<Reading.Value>()
        var durations: [TimeInterval] = []
        var failures = 0
        let end = Date.now.addingTimeInterval(device.seconds)
        while Date.now < end {
            let start = Date.now
            do {
                let reading = try await plugin.reading(of: "wan")
                durations.append(Date.now.timeIntervalSince(start))
                changes.add(reading.value, at: reading.date)
                if durations.count == 1 {
                    if case .rate = reading.value { print("MEASURE source: rate field") } else {
                        print("MEASURE source: counters")
                    }
                }
            } catch where error.connectionState == .unauthorized {
                // More requests could lock the sender out.
                throw error
            } catch {
                failures += 1
            }
            try await Task.sleep(for: .milliseconds(250))
        }
        try #require(!durations.isEmpty)
        print("MEASURE readings: \(durations.count), failures: \(failures)")
        print("MEASURE request time: \(Self.summary(durations))")
        print("MEASURE values changed: \(changes.count) times")
        print("MEASURE time between changes: \(Self.summary(changes.intervals))")
    }

    private static func summary(_ values: [TimeInterval]) -> String {
        guard !values.isEmpty else { return "none" }
        let sorted = values.sorted()
        func text(_ value: TimeInterval) -> String { String(format: "%.2f s", value) }
        return "median \(text(sorted[sorted.count / 2])), min \(text(sorted[0])), max \(text(sorted[sorted.count - 1]))"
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

struct ChangeTimesTests {
    @Test func countsOnlyChanges() {
        var changes = ChangeTimes<Int>()
        for (second, value) in [(0, 1), (1, 1), (2, 5), (3, 5), (5, 1)] {
            changes.add(value, at: Date(timeIntervalSinceReferenceDate: Double(second)))
        }
        #expect(changes.count == 2)
        // The time before the first change is unknown.
        #expect(changes.intervals == [3])
    }
}

/// When a polled value changed.
struct ChangeTimes<Value: Equatable> {
    private var last: Value?
    private var dates: [Date] = []

    var count: Int { dates.count }
    var intervals: [TimeInterval] { zip(dates.dropFirst(), dates).map { $0.timeIntervalSince($1) } }

    mutating func add(_ value: Value, at date: Date) {
        if let last, last != value { dates.append(date) }
        last = value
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
