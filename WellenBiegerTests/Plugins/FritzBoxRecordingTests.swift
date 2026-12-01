import Foundation
import Testing
@testable import WellenBieger

/// Runs the plugin against the responses recorded from a FRITZ!Box 5530 Fiber with
/// `scripts/record-fritzbox-fixtures.sh`.
struct FritzBoxRecordingTests {
    private let recording: Data

    init() throws {
        let url = try #require(Bundle(for: BundleMarker.self).url(forResource: "fritzbox-recording", withExtension: "json"))
        recording = try Data(contentsOf: url)
    }

    @Test func everyRecordedCounterGivesItsSample() async throws {
        let simulator = try Simulator(recording: recording)
        let plugin = try #require(FritzBoxPlugin(signIn: ["address": "box.test"]) { try simulator.respond(to: $0) })
        let stream = try #require(
            Connection(id: UUID(), pluginID: FritzBoxPlugin.id, tree: try await plugin.signIn()).automaticStream)
        let scale = try #require(stream.bandwidth)
        var calculator = RateCalculator(pointOfView: stream.pointOfView)
        // Signing in reads the first response.
        let count = try counters().count - 1
        #expect(count >= 20)
        var samples = 0
        for index in 0..<count {
            let reading = try await plugin.reading(of: stream.id)
            let timed = Reading(date: Date(timeIntervalSinceReferenceDate: Double(index) * 3), value: reading.value)
            guard let sample = calculator.sample(for: timed) else { continue }
            samples += 1
            // Some room for traffic that the box counts late.
            #expect(sample.download < scale.download * 1.5)
            #expect(sample.upload < scale.upload * 1.5)
        }
        #expect(samples == count - 1)
    }

    @Test func recordingHoldsOnlyTheFieldsThePluginReads() throws {
        let paths = try #require(try JSONSerialization.jsonObject(with: recording) as? [String: [String]])
        #expect(Set(paths.keys) == [
            "/igdupnp/control/WANCommonIFC1#GetCommonLinkProperties", "/igdupnp/control/WANCommonIFC1#GetAddonInfos",
        ])
        let names = paths.values.joined().flatMap { $0.matches(of: /<([^\/>]+)>/).map { String($0.1) } }
        #expect(Set(names).isSubset(of: [
            "s:Envelope", "s:Body", "u:GetCommonLinkPropertiesResponse", "u:GetAddonInfosResponse",
            "NewLayer1DownstreamMaxBitRate", "NewLayer1UpstreamMaxBitRate", "NewX_AVM_DE_TotalBytesReceived64",
            "NewX_AVM_DE_TotalBytesSent64",
        ]))
        #expect(!String(decoding: recording, as: UTF8.self).contains(/[0-9]+\.[0-9]+\.[0-9]+|([0-9A-F]{2}:){5}/))
        // The recording script starts the counters at a fixed number.
        #expect(try counters().first == [1_000_000_000, 1_000_000_000])
    }

    private func counters() throws -> [[Int]] {
        let paths = try #require(try JSONSerialization.jsonObject(with: recording) as? [String: [String]])
        return try #require(paths["/igdupnp/control/WANCommonIFC1#GetAddonInfos"]).map { body in
            body.matches(of: />([0-9]+)</).compactMap { Int($0.1) }
        }
    }
}

private final class BundleMarker {}
