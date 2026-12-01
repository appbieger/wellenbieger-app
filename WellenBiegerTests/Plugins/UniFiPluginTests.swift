import Foundation
import os
import Testing
@testable import WellenBieger

/// The responses in this file are written by hand to cover the parser's branches. They aren't recorded.
struct UniFiPluginTests {
    private let health = "/proxy/network/api/s/default/stat/health"
    private let device = "/proxy/network/api/s/default/stat/device"

    @Test func readsRateOfMainWAN() async throws {
        let plugin = try plugin([health: #"""
            {"data": [{"subsystem": "wan", "rx_bytes-r": 1, "tx_bytes-r": 2},
                      {"subsystem": "www", "rx_bytes-r": 1500.5, "tx_bytes-r": "250"}]}
            """#])
        #expect(try await plugin.reading(of: "wan").value == .rate(received: 1500.5, transmitted: 250))
    }

    @Test func readsRateOfOlderFirmware() async throws {
        let plugin = try plugin([health: #"""
            {"data": [{"subsystem": "www", "rx_bytes-r": null, "tx_bytes-r": {}},
                      {"subsystem": "wan", "rx_bytes-r": 10, "tx_bytes-r": 20}]}
            """#])
        #expect(try await plugin.reading(of: "wan").value == .rate(received: 10, transmitted: 20))
    }

    @Test func fallsBackToCountersOfGateway() async throws {
        let plugin = try plugin([
            health: #"{"data": [{"subsystem": "www"}]}"#,
            device: #"""
                {"data": [{"type": "usw", "uplink": {"rx_bytes": 1, "tx_bytes": 2}},
                          {"type": "udm", "uplink": {"rx_bytes": 18446744073709551615, "tx_bytes": "42"}}]}
                """#,
        ])
        #expect(try await plugin.reading(of: "wan").value == .counter(received: .max, transmitted: 42))
    }

    @Test(arguments: [
        #"{"data": []}"#,
        #"{"data": [{"type": "usw", "uplink": {"rx_bytes": 1, "tx_bytes": 2}}]}"#,
        #"{"data": [{"type": "udm", "uplink": {"rx_bytes": -1, "tx_bytes": 2}}]}"#,
        #"{"data": [{"type": "udm"}]}"#,
    ])
    func responseWithoutThroughputIsReported(devices: String) async throws {
        let plugin = try plugin([health: #"{"data": []}"#, device: devices])
        await #expect(throws: PluginError.noThroughput) { try await plugin.reading(of: "wan") }
    }

    @Test func signInReturnsOneStreamThatIsSelectedAutomatically() async throws {
        let plugin = try plugin([health: #"{"data": [{"subsystem": "www", "rx_bytes-r": 1, "tx_bytes-r": 2}]}"#])
        let connection = Connection(id: UUID(), pluginID: UniFiPlugin.id, tree: try await plugin.signIn())
        #expect(connection.automaticStream?.id == "wan")
        #expect(connection.automaticStream?.pointOfView == .internetLine)
    }

    @Test func unknownStreamHasNoThroughput() async throws {
        let plugin = try plugin([:])
        await #expect(throws: PluginError.noThroughput) { try await plugin.reading(of: "other") }
    }

    @Test(arguments: [
        (401, "", PluginError.unauthorized),
        (403, "", .forbidden),
        (404, "", .unexpectedResponse),
        (503, "<html></html>", .deviceBusy),
        (200, "", .unexpectedResponse),
        (200, "<html>Login</html>", .unexpectedResponse),
        (200, "{}", .unexpectedResponse),
        (200, #"{"data": [{"subsystem": "www", "rx_by"#, .unexpectedResponse),
        (200, #"{"meta": {"rc": "error", "msg": "api.err.LoginRequired"}, "data": []}"#, .unauthorized),
        (400, #"{"meta": {"rc": "error", "msg": "api.err.NoPermission"}, "data": []}"#, .forbidden),
        (400, #"{"meta": {"rc": "error", "msg": "api.err.NoSiteContext"}, "data": []}"#, .unexpectedResponse),
    ])
    func errorResponseIsReported(code: Int, body: String, expected: PluginError) async throws {
        let plugin = try #require(UniFiPlugin(signIn: signIn) { request in
            (Data(body.utf8), HTTPURLResponse(
                url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!)
        })
        await #expect(throws: expected) { try await plugin.signIn() }
    }

    @Test func errorOfCounterFallbackIsReported() async throws {
        let health = health
        let plugin = try #require(UniFiPlugin(signIn: signIn) { request in
            guard request.url?.path() == health else { throw URLError(.timedOut) }
            return (Data(#"{"data": []}"#.utf8), HTTPURLResponse(
                url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        })
        await #expect(throws: PluginError.unreachable) { try await plugin.reading(of: "wan") }
    }

    @Test(arguments: [PluginError.untrustedCertificate(fingerprint: "AA"), .cancelled, .hostNotFound])
    func transportErrorIsPassedOn(error: PluginError) async throws {
        let plugin = try #require(UniFiPlugin(signIn: signIn) { _ in throw error })
        await #expect(throws: error) { try await plugin.signIn() }
    }

    @Test func sendsKeyAsHeaderToConfiguredHostOnly() async throws {
        let sent = OSAllocatedUnfairLock<URLRequest?>(initialState: nil)
        let plugin = try #require(UniFiPlugin(signIn: ["address": " console.test:8443 ", "apiKey": " key\n"]) {
            request in
            sent.withLock { $0 = request }
            throw URLError(.timedOut)
        })
        _ = try? await plugin.signIn()
        let request = try #require(sent.withLock { $0 })
        #expect(request.url?.absoluteString == "https://console.test:8443\(health)")
        #expect(request.value(forHTTPHeaderField: "X-API-Key") == "key")
    }

    @Test(arguments: [
        ("console.test", "https://console.test"),
        ("https://console.test/", "https://console.test"),
        ("HTTPS://console.test:8443", "https://console.test:8443"),
        ("[fe80::1]", "https://[fe80::1]"),
    ])
    func acceptsAddress(address: String, url: String) {
        #expect(UniFiPlugin.baseURL(address: address)?.absoluteString == url)
    }

    @Test(arguments: [
        "", "  ", "https://", "http://console.test", "user@console.test", "console.test/path", "a b", "host:port", ":443",
    ])
    func rejectsAddress(address: String) {
        #expect(UniFiPlugin.baseURL(address: address) == nil)
        #expect(UniFiPlugin(signIn: ["address": address, "apiKey": "key"]) { _ in throw URLError(.badURL) } == nil)
    }

    @Test func missingKeyIsRejected() {
        #expect(UniFiPlugin(signIn: ["address": "console.test"]) { _ in throw URLError(.badURL) } == nil)
    }

    @Test func declaresAddressAndSecretKey() {
        #expect(UniFiPlugin.signInFields.map(\.id) == ["address", "apiKey"])
        #expect(UniFiPlugin.signInFields.map(\.isSecret) == [false, true])
    }

    private let signIn = ["address": "console.test", "apiKey": "key"]

    private func plugin(_ responses: [String: String]) throws -> UniFiPlugin {
        let json = responses.map { #""\#($0)": [\#($1)]"# }.joined(separator: ",")
        let simulator = try Simulator(recording: Data("{\(json)}".utf8))
        return try #require(UniFiPlugin(signIn: signIn) { try simulator.respond(to: $0) })
    }
}
