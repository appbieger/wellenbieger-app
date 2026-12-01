import Foundation
import Testing
@testable import WellenBieger

/// Runs the plugin against the responses recorded from a UDM Pro with `scripts/record-unifi-fixtures.sh`.
struct UniFiRecordingTests {
    private let health = "/proxy/network/api/s/default/stat/health"
    private let device = "/proxy/network/api/s/default/stat/device"
    private let recording: Data

    init() throws {
        let url = try #require(Bundle.main.url(forResource: "unifi-recording", withExtension: "json"))
        recording = try Data(contentsOf: url)
    }

    @Test func everyRecordedRateGivesASample() async throws {
        let plugin = try plugin(recording)
        var calculator = RateCalculator(pointOfView: .internetLine)
        let readings = try await readings(of: plugin, count: try responses(health).count)
        #expect(readings.first?.value == .rate(received: 8_628, transmitted: 41_066))
        for reading in readings { #expect(calculator.sample(for: reading) != nil) }
    }

    @Test func everyRecordedCounterGivesASampleInTheFallback() async throws {
        let onlyCounters = try JSONSerialization.data(
            withJSONObject: [health: [["data": [Any]()]], device: try responses(device)])
        let readings = try await readings(of: plugin(onlyCounters), count: try responses(device).count)
        #expect(readings.prefix(2).map(\.value) == [
            .counter(received: 1_000_000_000, transmitted: 1_000_000_000),
            .counter(received: 1_001_584_566, transmitted: 1_002_451_470),
        ])
        var calculator = RateCalculator(pointOfView: .internetLine)
        let samples = readings.enumerated().compactMap { index, reading in
            // The replay is faster than the recording.
            calculator.sample(for: Reading(
                date: Date(timeIntervalSinceReferenceDate: Double(index)), value: reading.value))
        }
        #expect(samples.count == readings.count - 1)
    }

    @Test func recordingHoldsOnlyFieldsThePluginReads() throws {
        for path in [health, device] {
            #expect(try keys(in: responses(path)).isSubset(of: [
                "data", "subsystem", "rx_bytes-r", "tx_bytes-r", "type", "uplink", "rx_bytes", "tx_bytes",
            ]))
        }
    }

    private func plugin(_ recording: Data) throws -> UniFiPlugin {
        let simulator = try Simulator(recording: recording)
        return try #require(UniFiPlugin(signIn: ["address": "console.test", "apiKey": "key"]) {
            try simulator.respond(to: $0)
        })
    }

    private func readings(of plugin: UniFiPlugin, count: Int) async throws -> [Reading] {
        #expect(count > 1)
        var readings: [Reading] = []
        for _ in 0..<count { readings.append(try await plugin.reading(of: "wan")) }
        return readings
    }

    private func responses(_ path: String) throws -> [[String: Any]] {
        let paths = try #require(try JSONSerialization.jsonObject(with: recording) as? [String: [[String: Any]]])
        return try #require(paths[path])
    }

    private func keys(in value: Any) -> Set<String> {
        switch value {
        case let object as [String: Any]: object.values.reduce(Set(object.keys)) { $0.union(keys(in: $1)) }
        case let array as [Any]: array.reduce([]) { $0.union(keys(in: $1)) }
        default: []
        }
    }
}
