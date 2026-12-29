import Foundation

/// Reads the main WAN line of a UniFi console from its official local API (ADR 0014).
struct UniFiPlugin: Plugin {
    static let id = "unifi"
    static let signInFields = [
        SignInField(id: "address", label: "unifi.address", isSecret: false, prompt: "unifi.address.prompt"),
        SignInField(id: "apiKey", label: "unifi.apiKey", isSecret: true, prompt: "signIn.required"),
    ]

    private let baseURL: URL
    private let apiKey: String
    private let transport: Transport

    init?(signIn values: [String: String], transport: @escaping Transport) {
        let apiKey = values["apiKey", default: ""].trimmingCharacters(in: .whitespacesAndNewlines)
        guard let baseURL = Self.baseURL(address: values["address", default: ""]), !apiKey.isEmpty else { return nil }
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.transport = transport
    }

    /// Connects to a real console.
    init?(credentials: Credentials) {
        guard let host = Self.baseURL(address: credentials.values["address", default: ""])?.host() else { return nil }
        let network = NetworkTransport(host: host, credentials: credentials)
        self.init(signIn: credentials.values, transport: { try await network.send($0) })
    }

    /// The console serves UniFi Network at the address of its API.
    static func webInterface(signIn values: [String: String]) -> URL? {
        baseURL(address: values["address", default: ""])
    }

    /// Accepts a host with an optional port, or an `https://` address copied from the browser, whose path is ignored.
    static func baseURL(address: String) -> URL? {
        var host = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if host.lowercased().hasPrefix("https://") {
            host.removeFirst("https://".count)
            host = String(host.prefix { !"/?#".contains($0) })
        }
        if host.hasSuffix("/") { host.removeLast() }
        guard !host.contains(where: { "/?#@\\".contains($0) || $0.isWhitespace }),
            let url = URL(string: "https://\(host)"), url.host()?.isEmpty == false
        else { return nil }
        return url
    }

    func signIn() async throws(PluginError) -> [StreamNode] {
        let sites = try await get("sites?limit=200", as: Page<Site>.self).data
        guard let site = sites.first(where: { $0.internalReference == "default" }) ?? sites.first else {
            throw .noThroughput
        }
        let devices = try await get("sites/\(Self.path(site.id))/devices?limit=200", as: Page<Device>.self).data
        guard let gateway = devices.first(where: \.hasGatewayFeature) ?? devices.first(where: \.hasGatewayModel) else {
            throw .noThroughput
        }
        let wan = Stream(id: "\(Self.path(site.id))/\(Self.path(gateway.id))", name: "WAN", pointOfView: .internetLine)
        _ = try await reading(of: wan.id)
        return [.stream(wan)]
    }

    func reading(of streamID: Stream.ID) async throws(PluginError) -> Reading {
        let ids = streamID.split(separator: "/").compactMap { UUID(uuidString: String($0)) }
        guard ids.count == 2 else { throw .noThroughput }
        let statistics = try await get(
            "sites/\(Self.path(ids[0]))/devices/\(Self.path(ids[1]))/statistics/latest", as: Statistics.self)
        guard let received = statistics.uplink?.rxRateBps, let transmitted = statistics.uplink?.txRateBps else {
            throw .noThroughput
        }
        return Reading(date: .now, value: .rate(received: received / 8, transmitted: transmitted / 8))
    }

    /// The API writes IDs in lower case, unlike `UUID`.
    private static func path(_ id: UUID) -> String {
        id.uuidString.lowercased()
    }

    private func get<Value: Decodable>(_ path: String, as type: Value.Type) async throws(PluginError) -> Value {
        guard let url = URL(string: "proxy/network/integration/v1/\(path)", relativeTo: baseURL) else {
            throw .unexpectedResponse
        }
        var request = URLRequest(url: url.absoluteURL)
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport(request)
        } catch {
            throw PluginError(transportError: error)
        }
        if let error = PluginError(response: response) { throw error }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw .unexpectedResponse
        }
    }
}

private struct Page<Entry: Decodable>: Decodable {
    let data: [Entry]
}

/// IDs are decoded as UUIDs, so nothing else can get into the path of a request.
private struct Site: Decodable {
    let id: UUID
    let internalReference: String
}

private struct Device: Decodable {
    let id: UUID
    let model: String
    let features: [String]

    var hasGatewayFeature: Bool { features.contains("gateway") }

    /// A UDM Pro doesn't report the documented feature.
    // ponytail: a list of names, which new gateways may not match. Find the root of the topology if that happens.
    var hasGatewayModel: Bool {
        ["UDM", "UDR", "UDW", "UCG", "UXG", "USG", "EFG", "Dream", "Gateway", "Express"].contains(where: model.contains)
    }
}

private struct Statistics: Decodable {
    struct Uplink: Decodable {
        /// Bits per second.
        let rxRateBps: Double?
        let txRateBps: Double?
    }

    let uplink: Uplink?
}
