import Foundation

/// Reads the main WAN line of a UniFi console from its local legacy API (ADR 0010).
struct UniFiPlugin: Plugin {
    static let id = "unifi"
    static let signInFields = [
        SignInField(id: "address", label: "unifi.address", isSecret: false),
        SignInField(id: "apiKey", label: "unifi.apiKey", isSecret: true),
    ]

    private static let mainWAN = Stream(id: "wan", name: "WAN", pointOfView: .internetLine)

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
        let network = NetworkTransport(host: host, confirmedFingerprint: credentials.confirmedFingerprint)
        self.init(signIn: credentials.values, transport: { try await network.send($0) })
    }

    /// Accepts a host with an optional port, with or without `https://`.
    static func baseURL(address: String) -> URL? {
        var host = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if host.lowercased().hasPrefix("https://") { host.removeFirst("https://".count) }
        if host.hasSuffix("/") { host.removeLast() }
        guard !host.contains(where: { "/?#@\\".contains($0) || $0.isWhitespace }),
            let url = URL(string: "https://\(host)"), url.host()?.isEmpty == false
        else { return nil }
        return url
    }

    func signIn() async throws(PluginError) -> [StreamNode] {
        _ = try await reading(of: Self.mainWAN.id)
        return [.stream(Self.mainWAN)]
    }

    func reading(of streamID: Stream.ID) async throws(PluginError) -> Reading {
        guard streamID == Self.mainWAN.id else { throw .noThroughput }
        if let rate = Self.rate(in: try await get("stat/health", as: Health.self)) {
            return Reading(date: .now, value: rate)
        }
        guard let counter = Self.counter(in: try await get("stat/device", as: Device.self)) else {
            throw .noThroughput
        }
        return Reading(date: .now, value: counter)
    }

    /// The WAN rate is in the subsystem `www`. Older firmware uses `wan`.
    private static func rate(in health: [Health]) -> Reading.Value? {
        for name in ["www", "wan"] {
            if let entry = health.first(where: { $0.subsystem?.value == name }),
                let received = entry.received?.value, let transmitted = entry.transmitted?.value {
                return .rate(received: received, transmitted: transmitted)
            }
        }
        return nil
    }

    private static func counter(in devices: [Device]) -> Reading.Value? {
        let gateway = devices.first { ["udm", "ugw", "uxg"].contains($0.type?.value) }
        guard let received = gateway?.uplink?.received?.value, let transmitted = gateway?.uplink?.transmitted?.value
        else { return nil }
        return .counter(received: received, transmitted: transmitted)
    }

    private func get<Entry: Decodable>(_ path: String, as type: Entry.Type) async throws(PluginError) -> [Entry] {
        var request = URLRequest(url: baseURL.appending(path: "proxy/network/api/s/default/\(path)"))
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport(request)
        } catch {
            throw PluginError(transportError: error)
        }
        // The API sends its own error code with various status codes.
        switch try? JSONDecoder().decode(ErrorEnvelope.self, from: data).meta.msg {
        case "api.err.LoginRequired": throw .unauthorized
        case "api.err.NoPermission": throw .forbidden
        default: break
        }
        if let error = PluginError(response: response) { throw error }
        do {
            return try JSONDecoder().decode(Envelope<Entry>.self, from: data).data
        } catch {
            throw .unexpectedResponse
        }
    }
}

private struct ErrorEnvelope: Decodable {
    struct Meta: Decodable {
        let msg: String
    }

    let meta: Meta
}

private struct Envelope<Entry: Decodable>: Decodable {
    let data: [Entry]
}

private struct Health: Decodable {
    let subsystem: Lenient<String>?
    let received: Lenient<Double>?
    let transmitted: Lenient<Double>?

    enum CodingKeys: String, CodingKey {
        case subsystem
        case received = "rx_bytes-r"
        case transmitted = "tx_bytes-r"
    }
}

private struct Device: Decodable {
    struct Uplink: Decodable {
        let received: Lenient<UInt64>?
        let transmitted: Lenient<UInt64>?

        enum CodingKeys: String, CodingKey {
            case received = "rx_bytes"
            case transmitted = "tx_bytes"
        }
    }

    let type: Lenient<String>?
    let uplink: Uplink?
}

/// A value the API sends as itself or as a string. Anything else is `nil`, so it can't invalidate the whole response.
private struct Lenient<Value: Decodable & LosslessStringConvertible>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Value.self) {
            self.value = value
        } else {
            value = (try? container.decode(String.self)).flatMap(Value.init)
        }
    }
}
