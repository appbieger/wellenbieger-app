import Foundation
import os
import Testing
@testable import WellenBieger

/// The responses in this file are written by hand to cover the parser's branches. They aren't recorded.
struct UniFiPluginTests {
    private static let site = "11111111-1111-1111-1111-111111111111"
    private static let otherSite = "22222222-2222-2222-2222-222222222222"
    private static let gateway = "abcdef33-3333-3333-3333-333333333333"
    private static let aSwitch = "44444444-4444-4444-4444-444444444444"
    private static let base = "/proxy/network/integration/v1/sites"

    private let streamID = "\(site)/\(gateway)"
    private let statisticsPath = "\(base)/\(site)/devices/\(gateway)/statistics/latest"
    private let signIn = ["address": "console.test", "apiKey": "key"]

    @Test func signInFindsTheGatewayOfTheDefaultSite() async throws {
        let plugin = try plugin(responses())
        let connection = Connection(id: UUID(), pluginID: UniFiPlugin.id, tree: try await plugin.signIn())
        #expect(connection.automaticStream?.id == streamID)
        #expect(connection.automaticStream?.pointOfView == .internetLine)
    }

    @Test(arguments: ["UDM Pro", "Dream Machine Pro", "UCG Ultra"])
    func signInFindsAGatewayByItsModel(model: String) async throws {
        let plugin = try plugin(responses(devices: """
            {"data": [{"id": "\(Self.aSwitch)", "model": "U7 Pro", "features": ["accessPoint"]},
                      {"id": "\(Self.gateway)", "model": "\(model)", "features": ["switching"]}]}
            """))
        #expect(try await plugin.signIn().flatMap(\.streams).map(\.id) == [streamID])
    }

    @Test func signInTakesTheFirstSiteWithoutADefaultSite() async throws {
        let plugin = try plugin(responses(
            sites: #"{"data": [{"id": "\#(Self.site)", "internalReference": "abc"}]}"#))
        #expect(try await plugin.signIn().flatMap(\.streams).map(\.id) == [streamID])
    }

    @Test(arguments: [
        (#"{"data": []}"#, nil),
        (nil, #"{"data": []}"#),
        (nil, #"{"data": [{"id": "\#(aSwitch)", "model": "USW Pro 24", "features": ["switching", "accessPoint"]}]}"#),
    ] as [(String?, String?)])
    func consoleWithoutAGatewayHasNoThroughput(sites: String?, devices: String?) async throws {
        let plugin = try plugin(responses(sites: sites, devices: devices))
        await #expect(throws: PluginError.noThroughput) { try await plugin.signIn() }
    }

    @Test func idThatIsNoUUIDIsRejected() async throws {
        let plugin = try plugin(responses(sites: #"{"data": [{"id": "../users", "internalReference": "default"}]}"#))
        await #expect(throws: PluginError.unexpectedResponse) { try await plugin.signIn() }
    }

    @Test func readsTheRateInBytes() async throws {
        let plugin = try plugin(responses(statistics: #"{"uplink": {"rxRateBps": 8000, "txRateBps": 12}, "uptimeSec": 1}"#))
        #expect(try await plugin.reading(of: streamID).value == .rate(received: 1_000, transmitted: 1.5))
    }

    @Test(arguments: [
        "{}", #"{"uplink": {}}"#, #"{"uplink": {"rxRateBps": 1}}"#, #"{"uplink": {"rxRateBps": null, "txRateBps": 1}}"#,
    ])
    func statisticsWithoutARateHaveNoThroughput(statistics: String) async throws {
        let plugin = try plugin(responses(statistics: statistics))
        await #expect(throws: PluginError.noThroughput) { try await plugin.reading(of: streamID) }
    }

    @Test(arguments: ["other", "", "\(site)", "\(site)/..", "\(site)/\(gateway)/\(gateway)"])
    func unknownStreamHasNoThroughput(id: String) async throws {
        let plugin = try plugin([:])
        await #expect(throws: PluginError.noThroughput) { try await plugin.reading(of: id) }
    }

    @Test(arguments: [
        (401, #"{"code": "api.authentication.missing-credentials", "statusCode": 401}"#, PluginError.unauthorized),
        (403, "", .forbidden),
        (404, "", .unexpectedResponse),
        (429, "", .rateLimited(retryAfter: nil)),
        (503, "<html></html>", .deviceBusy),
        (200, "", .unexpectedResponse),
        (200, "<html>Login</html>", .unexpectedResponse),
        (200, "[]", .unexpectedResponse),
        (200, #"{"data": [{"id": "1111"#, .unexpectedResponse),
    ])
    func errorResponseIsReported(code: Int, body: String, expected: PluginError) async throws {
        let plugin = try #require(UniFiPlugin(signIn: signIn) { request in
            (Data(body.utf8), HTTPURLResponse(
                url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!)
        })
        await #expect(throws: expected) { try await plugin.signIn() }
        await #expect(throws: expected) { try await plugin.reading(of: streamID) }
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
        #expect(request.url?.absoluteString == "https://console.test:8443\(Self.base)?limit=200")
        #expect(request.value(forHTTPHeaderField: "X-API-Key") == "key")
        #expect(request.httpMethod == "GET")
    }

    @Test(arguments: [
        ("console.test", "https://console.test"),
        ("https://console.test/", "https://console.test"),
        ("HTTPS://console.test:8443", "https://console.test:8443"),
        ("[fe80::1]", "https://[fe80::1]"),
        ("https://console.test/network/default/dashboard", "https://console.test"),
    ])
    func acceptsAddress(address: String, url: String) {
        #expect(UniFiPlugin.baseURL(address: address)?.absoluteString == url)
    }

    @Test func webInterfaceIsTheConsole() {
        #expect(UniFiPlugin.webInterface(signIn: ["address": "console.test:8443"])?.absoluteString
            == "https://console.test:8443")
        #expect(UniFiPlugin.webInterface(signIn: ["address": "a b"]) == nil)
    }

    @Test(arguments: [
        "", "  ", "https://", "http://console.test", "user@console.test", "console.test/path", "https://user@console.test/x", "a b", "host:port", ":443",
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

    private func responses(
        sites: String? = nil, devices: String? = nil, statistics: String? = nil
    ) -> [String: String] {
        [
            Self.base: sites ?? """
                {"data": [{"id": "\(Self.otherSite)", "internalReference": "abc"},
                          {"id": "\(Self.site)", "internalReference": "default"}]}
                """,
            "\(Self.base)/\(Self.site)/devices": devices ?? """
                {"data": [{"id": "\(Self.aSwitch)", "model": "USW Pro 24", "features": ["switching"]},
                          {"id": "\(Self.gateway)", "model": "New", "features": ["switching", "gateway"]}]}
                """,
            statisticsPath: statistics ?? #"{"uplink": {"rxRateBps": 8, "txRateBps": 16}}"#,
        ]
    }

    private func plugin(_ responses: [String: String]) throws -> UniFiPlugin {
        let json = responses.map { #""\#($0)": [\#($1)]"# }.joined(separator: ",")
        let simulator = try Simulator(recording: Data("{\(json)}".utf8))
        return try #require(UniFiPlugin(signIn: signIn) { try simulator.respond(to: $0) })
    }
}
