import Foundation
import Testing
@testable import WellenBieger

/// Runs the plugin against the responses recorded from a UDM Pro with `scripts/record-unifi-fixtures.sh`.
struct UniFiRecordingTests {
    private let recording: Data

    init() throws {
        let url = try #require(Bundle.main.url(forResource: "unifi-recording", withExtension: "json"))
        recording = try Data(contentsOf: url)
    }

    @Test func everyRecordedRateGivesItsSample() async throws {
        let simulator = try Simulator(recording: recording)
        let plugin = try #require(UniFiPlugin(signIn: ["address": "console.test", "apiKey": "key"]) {
            try simulator.respond(to: $0)
        })
        let stream = try #require(
            Connection(id: UUID(), pluginID: UniFiPlugin.id, tree: try await plugin.signIn()).automaticStream)
        var calculator = RateCalculator(pointOfView: stream.pointOfView)

        // Signing in reads the first response.
        let expected = try rates().dropFirst()
        #expect(expected.count >= 20)
        for rate in expected {
            let sample = calculator.sample(for: try await plugin.reading(of: stream.id))
            #expect(sample?.download == rate.received)
            #expect(sample?.upload == rate.transmitted)
        }
    }

    @Test func recordingHoldsOnlyFieldsThePluginReadsAndNoRealIDs() throws {
        let paths = try #require(try JSONSerialization.jsonObject(with: recording) as? [String: Any])
        #expect(paths.count == 3)
        #expect(Set(paths.values.flatMap(keys)).isSubset(of: [
            "data", "id", "internalReference", "model", "features", "uplink", "rxRateBps", "txRateBps",
        ]))
        let text = String(decoding: recording, as: UTF8.self)
        let ids = Set(text.matches(of: /[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}/).map { String($0.output.0) })
        #expect(ids == ["11111111-1111-1111-1111-111111111111", "22222222-2222-2222-2222-222222222222"])
    }

    private func rates() throws -> [(received: Double, transmitted: Double)] {
        let paths = try #require(try JSONSerialization.jsonObject(with: recording) as? [String: [[String: Any]]])
        let statistics = try #require(paths.first { $0.key.hasSuffix("statistics/latest") }?.value)
        return try statistics.map {
            let uplink = try #require($0["uplink"] as? [String: Double])
            return (try #require(uplink["rxRateBps"]), try #require(uplink["txRateBps"]))
        }
    }

    private func keys(in value: Any) -> Set<String> {
        switch value {
        case let object as [String: Any]: object.values.reduce(Set(object.keys)) { $0.union(keys(in: $1)) }
        case let array as [Any]: array.reduce([]) { $0.union(keys(in: $1)) }
        default: []
        }
    }
}
