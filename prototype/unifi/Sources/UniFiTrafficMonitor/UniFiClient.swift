import Foundation

/// Wie der Durchsatz ermittelt wird.
enum MeasureMode: String, CaseIterable, Identifiable {
    /// `stat/health` liefert `rx_bytes-r` / `tx_bytes-r` (Bytes pro Sekunde) direkt.
    case rateField
    /// `stat/device` liefert kumulierte Byte-Zähler des Gateway-Uplinks; die App bildet die Differenz.
    case counterDelta

    var id: String { rawValue }
    var label: String {
        switch self {
        case .rateField: return "Rate-Feld (stat/health)"
        case .counterDelta: return "Zähler-Differenz (stat/device)"
        }
    }
}

enum UniFiError: LocalizedError {
    case badURL
    case http(Int)
    case unexpectedJSON(String)

    var errorDescription: String? {
        switch self {
        case .badURL: return "Ungültige Adresse"
        case .http(let code):
            return code == 401 ? "401: API-Key ungültig" : "HTTP-Fehler \(code)"
        case .unexpectedJSON(let detail): return "Unerwartete Antwort: \(detail)"
        }
    }
}

/// Ein Rohmesswert vom Gateway.
struct RawReading {
    enum Kind {
        case rate(downBytesPerSec: Double, upBytesPerSec: Double)
        case counter(rxBytes: Double, txBytes: Double)
    }
    let kind: Kind
    let date: Date
}

/// Spricht mit der lokalen UniFi-Network-API der Dream Machine.
final class UniFiClient: NSObject, URLSessionDelegate {
    let host: String
    let apiKey: String
    let site: String

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 3
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    init(host: String, apiKey: String, site: String = "default") {
        self.host = host.trimmingCharacters(in: .whitespacesAndNewlines)
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.site = site
    }

    func fetch(mode: MeasureMode) async throws -> RawReading {
        switch mode {
        case .rateField: return try await fetchHealth()
        case .counterDelta: return try await fetchDeviceCounters()
        }
    }

    // MARK: - Endpunkte

    private func fetchHealth() async throws -> RawReading {
        let data = try await get("stat/health")
        // WAN-Rate steckt im Subsystem "www", ältere Firmware nutzt "wan".
        for name in ["www", "wan"] {
            if let entry = data.first(where: { $0["subsystem"] as? String == name }),
               let rx = number(entry["rx_bytes-r"]),
               let tx = number(entry["tx_bytes-r"]) {
                return RawReading(kind: .rate(downBytesPerSec: rx, upBytesPerSec: tx), date: Date())
            }
        }
        throw UniFiError.unexpectedJSON("kein www/wan-Subsystem mit rx_bytes-r")
    }

    private func fetchDeviceCounters() async throws -> RawReading {
        let data = try await get("stat/device")
        let gatewayTypes: Set<String> = ["udm", "ugw", "uxg"]
        guard let gw = data.first(where: { gatewayTypes.contains(($0["type"] as? String) ?? "") }),
              let uplink = gw["uplink"] as? [String: Any],
              let rx = number(uplink["rx_bytes"]),
              let tx = number(uplink["tx_bytes"]) else {
            throw UniFiError.unexpectedJSON("kein Gateway mit uplink.rx_bytes gefunden")
        }
        return RawReading(kind: .counter(rxBytes: rx, txBytes: tx), date: Date())
    }

    // MARK: - HTTP

    private func get(_ path: String) async throws -> [[String: Any]] {
        guard let url = URL(string: "https://\(host)/proxy/network/api/s/\(site)/\(path)") else {
            throw UniFiError.badURL
        }
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "X-API-Key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (body, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw UniFiError.http(http.statusCode)
        }
        guard let json = try JSONSerialization.jsonObject(with: body) as? [String: Any],
              let list = json["data"] as? [[String: Any]] else {
            throw UniFiError.unexpectedJSON("kein data-Array")
        }
        return list
    }

    private func number(_ value: Any?) -> Double? {
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s) }
        return nil
    }

    // MARK: - TLS

    /// Die UDM Pro nutzt ein selbstsigniertes Zertifikat. Akzeptiert wird es nur
    /// für genau den konfigurierten Host – für einen Prototyp im LAN vertretbar.
    func urlSession(_ session: URLSession,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let hostOnly = host.split(separator: ":").first.map(String.init) ?? host
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           challenge.protectionSpace.host == hostOnly,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}
