import Foundation
import os
import Testing
@testable import WellenBieger

/// The responses in this file are written by hand to cover the parser's branches. They aren't recorded.
struct FritzBoxPluginTests {
    private static let link = "/igdupnp/control/WANCommonIFC1#GetCommonLinkProperties"
    private static let info = "/igdupnp/control/WANCommonIFC1#GetAddonInfos"

    @Test func signInFindsTheLineAndItsBandwidth() async throws {
        let connection = Connection(id: UUID(), pluginID: FritzBoxPlugin.id, tree: try await plugin().signIn())
        #expect(connection.automaticStream?.pointOfView == .internetLine)
        #expect(connection.automaticStream?.bandwidth == Bandwidth(download: 103_000_000, upload: 53_000_000))
    }

    @Test(arguments: ["0", "", "x"])
    func lineWithoutBandwidthHasNoScale(down: String) async throws {
        let streams = try await plugin(link: linkXML(down: down)).signIn().flatMap(\.streams)
        #expect(streams.count == 1)
        #expect(streams.first?.bandwidth == nil)
    }

    @Test func readsTheCounters() async throws {
        let reading = try await plugin(info: infoXML(received: "4093959825514", sent: " 447061544948\n")).reading(of: "wan")
        #expect(reading.value == .counter(received: 4_093_959_825_514, transmitted: 447_061_544_948))
    }

    @Test(arguments: [("", "1"), ("1", ""), ("x", "1"), ("-1", "1"), ("0", "0"), ("18446744073709551616", "1")])
    func missingCounterIsNoThroughput(received: String, sent: String) async throws {
        let plugin = try plugin(info: infoXML(received: received, sent: sent))
        await #expect(throws: PluginError.noThroughput) { try await plugin.reading(of: "wan") }
        await #expect(throws: PluginError.noThroughput) { try await plugin.signIn() }
    }

    @Test func unknownStreamHasNoThroughput() async throws {
        let plugin = try plugin()
        await #expect(throws: PluginError.noThroughput) { try await plugin.reading(of: "other") }
    }

    @Test(arguments: [
        (401, "", PluginError.unauthorized), (403, "", .forbidden), (404, "", .unexpectedResponse),
        (500, "<f><errorCode>401</errorCode></f>", .noThroughput), (500, "", .deviceBusy), (503, "", .deviceBusy),
        (200, "", .unexpectedResponse), (200, "<html>Login", .unexpectedResponse), (200, "{}", .unexpectedResponse),
        (200, "<r><a>1</a></r>", .noThroughput),
    ])
    func errorResponseIsReported(code: Int, body: String, expected: PluginError) async throws {
        let plugin = try #require(FritzBoxPlugin(signIn: ["address": "box.test"]) { request in
            (Data(body.utf8), HTTPURLResponse(
                url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!)
        })
        await #expect(throws: expected) { try await plugin.signIn() }
        await #expect(throws: expected) { try await plugin.reading(of: "wan") }
    }

    @Test(arguments: [("fritz.box", "http://fritz.box"), ("box.test:49443", "http://box.test"), ("[fe80::1]", "http://[fe80::1]")])
    func webInterfaceUsesTheStandardPort(address: String, url: String) {
        #expect(FritzBoxPlugin.webInterface(signIn: ["address": address])?.absoluteString == url)
    }

    @Test(arguments: [PluginError.untrustedCertificate(fingerprint: "AA"), .cancelled, .hostNotFound])
    func transportErrorIsPassedOn(error: PluginError) async throws {
        let plugin = try #require(FritzBoxPlugin(signIn: ["address": "box.test"]) { _ in throw error })
        await #expect(throws: error) { try await plugin.signIn() }
    }

    @Test func sendsOnlySOAPToTheConfiguredHost() async throws {
        let sent = OSAllocatedUnfairLock<URLRequest?>(initialState: nil)
        let plugin = try #require(FritzBoxPlugin(signIn: ["address": " http://box.test:444/ "]) { request in
            sent.withLock { $0 = request }
            throw URLError(.timedOut)
        })
        _ = try? await plugin.signIn()
        let request = try #require(sent.withLock { $0 })
        #expect(request.url?.absoluteString == "https://box.test:444/igdupnp/control/WANCommonIFC1")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "SOAPAction")?.hasSuffix("#GetCommonLinkProperties") == true)
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test(arguments: [
        ("fritz.box", "https://fritz.box:49443"), ("http://fritz.box/", "https://fritz.box:49443"),
        ("https://fritz.box:444", "https://fritz.box:444"), ("[fe80::1]", "https://[fe80::1]:49443"),
        ("http://fritz.box/#/network", "https://fritz.box:49443"), ("https://fritz.box/?lp=net", "https://fritz.box:49443"),
    ])
    func acceptsAddress(address: String, url: String) {
        #expect(FritzBoxPlugin.baseURL(address: address)?.absoluteString == url)
    }

    @Test(arguments: ["", "http://", "user@fritz.box", "fritz.box/path", "a b"])
    func rejectsAddress(address: String) {
        #expect(FritzBoxPlugin.baseURL(address: address) == nil)
        #expect(FritzBoxPlugin(signIn: ["address": address]) { _ in throw URLError(.badURL) } == nil)
    }

    @Test func declaresOnlyAnAddress() {
        #expect(FritzBoxPlugin.signInFields.map(\.id) == ["address"])
        #expect(FritzBoxPlugin.pollInterval < UniFiPlugin.pollInterval)
    }

    private func linkXML(down: String = "103000000") -> String {
        "<r><NewLayer1DownstreamMaxBitRate>\(down)</NewLayer1DownstreamMaxBitRate>"
            + "<NewLayer1UpstreamMaxBitRate>53000000</NewLayer1UpstreamMaxBitRate></r>"
    }

    private func infoXML(received: String = "1000", sent: String = "500") -> String {
        "<r><NewX_AVM_DE_TotalBytesReceived64>\(received)</NewX_AVM_DE_TotalBytesReceived64>"
            + "<NewX_AVM_DE_TotalBytesSent64>\(sent)</NewX_AVM_DE_TotalBytesSent64></r>"
    }

    private func plugin(link: String? = nil, info: String? = nil) throws -> FritzBoxPlugin {
        let recording = try JSONSerialization.data(withJSONObject: [
            Self.link: [link ?? linkXML()], Self.info: [info ?? infoXML()],
        ])
        let simulator = try Simulator(recording: recording)
        return try #require(FritzBoxPlugin(signIn: ["address": "box.test"]) { try simulator.respond(to: $0) })
    }
}
