import Foundation

/// Reads the WAN line of a FRITZ!Box from its Internet Gateway Device interface, without a password (ADR 0016).
struct FritzBoxPlugin: Plugin {
    static let id = "fritzbox"
    static let signInFields = [
        SignInField(
            id: "address", label: "fritzbox.address", isSecret: false, prompt: "fritzbox.address.prompt",
            defaultValue: "fritz.box"),
    ]
    // The moment a new counter value is first seen counts as its time, so a short interval gives a steadier rate.
    static let pollInterval = Duration.milliseconds(250)

    /// The box counts every three seconds.
    static let graphDelay: TimeInterval = 3.5

    private static let streamID = "wan"
    private static let defaultPort = 49443
    private static let service = "urn:schemas-upnp-org:service:WANCommonInterfaceConfig:1"
    private static let path = "/igdupnp/control/WANCommonIFC1"

    private let baseURL: URL
    private let transport: Transport

    init?(signIn values: [String: String], transport: @escaping Transport) {
        guard let baseURL = Self.baseURL(address: values["address", default: ""]) else { return nil }
        self.baseURL = baseURL
        self.transport = transport
    }

    /// Connects to a real box.
    init?(credentials: Credentials) {
        guard let host = Self.baseURL(address: credentials.values["address", default: ""])?.host() else { return nil }
        let network = NetworkTransport(host: host, confirmedFingerprint: credentials.confirmedFingerprint)
        self.init(signIn: credentials.values, transport: { try await network.send($0) })
    }

    /// The user interface runs on the standard port, not on the one of IGD, and the box redirects to HTTPS itself.
    static func webInterface(signIn values: [String: String]) -> URL? {
        guard let url = baseURL(address: values["address", default: ""]),
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        // Keeps the brackets of an IPv6 address, which `host()` drops.
        components.scheme = "http"
        components.port = nil
        return components.url
    }

    /// Accepts a host with an optional port. A copied `http://` is ignored: the plugin only ever uses HTTPS.
    static func baseURL(address: String) -> URL? {
        var host = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if host.lowercased().hasPrefix("http://") { host.removeFirst("http://".count) }
        guard let url = UniFiPlugin.baseURL(address: host) else { return nil }
        if url.port != nil { return url }
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.port = defaultPort
        return components?.url
    }

    func signIn() async throws(PluginError) -> [StreamNode] {
        let link = try await call("GetCommonLinkProperties")
        // Rejects a box without counters before the app shows it as connected.
        _ = try await reading(of: Self.streamID)
        return [.stream(Stream(
            id: Self.streamID, name: "WAN", pointOfView: .internetLine, bandwidth: Self.bandwidth(of: link)))]
    }

    func reading(of streamID: Stream.ID) async throws(PluginError) -> Reading {
        guard streamID == Self.streamID else { throw .noThroughput }
        let info = try await call("GetAddonInfos")
        guard let received = info["NewX_AVM_DE_TotalBytesReceived64"].flatMap(UInt64.init),
            let transmitted = info["NewX_AVM_DE_TotalBytesSent64"].flatMap(UInt64.init),
            // The documented value of a box that doesn't count.
            received > 0 || transmitted > 0
        else { throw .noThroughput }
        return Reading(date: .now, value: .counter(received: received, transmitted: transmitted))
    }

    private static func bandwidth(of link: [String: String]) -> Bandwidth? {
        guard let download = link["NewLayer1DownstreamMaxBitRate"].flatMap(Double.init),
            let upload = link["NewLayer1UpstreamMaxBitRate"].flatMap(Double.init)
        else { return nil }
        return Bandwidth(download: download, upload: upload)
    }

    private func call(_ action: String) async throws(PluginError) -> [String: String] {
        guard let url = URL(string: Self.path, relativeTo: baseURL) else { throw .unexpectedResponse }
        var request = URLRequest(url: url.absoluteURL)
        request.httpMethod = "POST"
        request.setValue(#"text/xml; charset="utf-8""#, forHTTPHeaderField: "Content-Type")
        request.setValue("\(Self.service)#\(action)", forHTTPHeaderField: "SOAPAction")
        request.httpBody = Data("""
            <?xml version="1.0" encoding="utf-8"?><s:Envelope \
            xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" \
            s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/"><s:Body>\
            <u:\(action) xmlns:u="\(Self.service)"></u:\(action)></s:Body></s:Envelope>
            """.utf8)
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport(request)
        } catch {
            throw PluginError(transportError: error)
        }
        let values = LeafParser.parse(data)
        // A SOAP fault: the box doesn't know or allow the action.
        if response.statusCode == 500, values?["errorCode"] != nil { throw .noThroughput }
        if let error = PluginError(response: response) { throw error }
        guard let values else { throw .unexpectedResponse }
        return values
    }
}

/// The texts of all elements without children, by name.
private final class LeafParser: NSObject, XMLParserDelegate {
    private var values: [String: String] = [:]
    private var text = ""

    /// `nil` if the data isn't XML.
    static func parse(_ data: Data) -> [String: String]? {
        let delegate = LeafParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        return parser.parse() ? delegate.values : nil
    }

    func parser(
        _ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
        attributes: [String: String]
    ) {
        text = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !value.isEmpty { values[name] = value }
        text = ""
    }
}
