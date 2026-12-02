import Foundation
import Testing
@testable import WellenBieger

struct PluginErrorTests {
    @Test(arguments: [
        (URLError.Code.cannotFindHost, PluginError.hostNotFound),
        (.dnsLookupFailed, .hostNotFound),
        (.notConnectedToInternet, .offline),
        (.cannotConnectToHost, .unreachable),
        (.networkConnectionLost, .unreachable),
        (.timedOut, .unreachable),
        (.secureConnectionFailed, .insecureConnection),
        (.serverCertificateUntrusted, .insecureConnection),
        (.serverCertificateHasBadDate, .insecureConnection),
        (.appTransportSecurityRequiresSecureConnection, .insecureConnection),
        (.badServerResponse, .unexpectedResponse),
        (.cannotParseResponse, .unexpectedResponse),
        (.cancelled, .cancelled),
    ])
    func networkError(code: URLError.Code, expected: PluginError) {
        #expect(PluginError(transportError: URLError(code)) == expected)
    }

    @Test func otherTransportErrors() {
        #expect(PluginError(transportError: CancellationError()) == .cancelled)
        #expect(PluginError(transportError: PluginError.forbidden) == .forbidden)
        #expect(PluginError(transportError: CocoaError(.fileNoSuchFile)) == .unreachable)
    }

    @Test(arguments: [
        (200, nil), (204, nil), (302, .unexpectedResponse), (400, .unexpectedResponse), (401, .unauthorized),
        (403, .forbidden), (404, .unexpectedResponse), (408, .deviceBusy), (429, .rateLimited(retryAfter: nil)),
        (500, .deviceBusy), (502, .deviceBusy), (503, .deviceBusy), (504, .deviceBusy),
    ] as [(Int, PluginError?)])
    func statusCode(code: Int, expected: PluginError?) throws {
        #expect(PluginError(response: try response(code)) == expected)
    }

    @Test(arguments: [
        ("5", 5), ("5.37", 5.37), ("0", 0), ("-1", nil), ("inf", nil), ("nan", nil), ("soon", nil), ("", nil),
    ] as [(String, TimeInterval?)])
    func rateLimitWaitingTime(header: String, expected: TimeInterval?) throws {
        #expect(PluginError(response: try response(429, headers: ["Retry-After": header]))
            == .rateLimited(retryAfter: expected))
    }

    @Test(arguments: [
        (.hostNotFound, .unreachable), (.offline, .unreachable), (.unreachable, .unreachable),
        (.untrustedCertificate(fingerprint: "AA"), .unreachable), (.insecureConnection, .unreachable),
        (.unauthorized, .unauthorized), (.forbidden, .unauthorized), (.deviceBusy, .unreachable),
        (.rateLimited(retryAfter: 1), .unreachable), (.unexpectedResponse, .unreachable),
        (.noThroughput, .unreachable), (.cancelled, nil),
    ] as [(PluginError, Connection.State?)])
    func connectionState(error: PluginError, expected: Connection.State?) {
        #expect(error.connectionState == expected)
    }

    @Test func everyErrorTheUserCanFixHasHelp() {
        let errors: [PluginError] = [
            .hostNotFound, .offline, .unreachable, .insecureConnection, .unauthorized, .forbidden, .deviceBusy,
            .rateLimited(retryAfter: nil), .unexpectedResponse, .noThroughput,
        ]
        for plugin in PluginKind.allCases {
            for error in errors { #expect(plugin.help(for: error) != nil, "\(plugin) \(error)") }
            #expect(plugin.help(for: .cancelled) == nil)
            // The sheet shows the certificate itself.
            #expect(plugin.help(for: .untrustedCertificate(fingerprint: "AA")) == nil)
        }
        #expect(PluginKind.fritzbox.help(for: .unreachable)?.key == "error.fritzbox.upnp")
        #expect(PluginKind.unifi.help(for: .unreachable)?.key == "error.unreachable")
    }

    private func response(_ code: Int, headers: [String: String] = [:]) throws -> HTTPURLResponse {
        let url = try #require(URL(string: "https://console.test"))
        return try #require(HTTPURLResponse(
            url: url, statusCode: code, httpVersion: nil, headerFields: headers))
    }
}
