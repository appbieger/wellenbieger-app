import Foundation
import Testing
@testable import WellenBieger

/// Measures whether the UniFi plugin works through the cloud connector of Site Manager, which forwards the requests
/// to the console's local API (see IDEAS.md). Run it with `scripts/test-unifi-cloud.sh`.
/// The output contains no keys, IDs, or host names.
@Suite(.serialized, .enabled(if: CloudAccount.current != nil, "Set UNIFI_CLOUD_KEY."))
struct UniFiCloudDeviceTests {
    private let account: CloudAccount

    init() throws {
        account = try #require(CloudAccount.current)
    }

    @Test func signInFindsTheMainWAN() async throws {
        let connection = Connection(id: UUID(), pluginID: UniFiPlugin.id, tree: try await plugin().signIn())
        #expect(connection.automaticStream?.pointOfView == .internetLine)
    }

    /// Not a test of correctness: it prints how often new values arrive through the cloud, how long a request takes,
    /// and whether Site Manager limits the requests.
    @Test func measureUpdateRate() async throws {
        let plugin = try await plugin()
        let streamID = try #require(try await plugin.signIn().flatMap(\.streams).first).id
        var pauses = PauseLog("cloud")
        var durations: [TimeInterval] = []
        var failures: [String: Int] = [:]
        let start = Date.now
        while Date.now.timeIntervalSince(start) < account.seconds {
            var pause = Duration.seconds(1)
            do {
                let before = Date.now
                let reading = try await plugin.reading(of: streamID)
                durations.append(Date.now.timeIntervalSince(before))
                var calculator = RateCalculator(pointOfView: .internetLine)
                if let sample = calculator.sample(for: reading) {
                    pauses.add(sample, at: Date.now.timeIntervalSince(start))
                }
            } catch {
                failures["\(error)", default: 0] += 1
                if case .rateLimited(let seconds) = error { pause = .seconds(min(seconds ?? 5, 60)) }
                // More requests could lock the key out.
                if error.connectionState == .unauthorized { throw error }
            }
            try await Task.sleep(for: pause)
        }
        let sorted = durations.sorted()
        try #require(!sorted.isEmpty)
        print("MEASURE readings: \(sorted.count), "
            + String(format: "request time median: %.2f s, slowest: %.2f s", sorted[sorted.count / 2], sorted.last!))
        for (error, count) in failures.sorted(by: { $0.key < $1.key }) { print("MEASURE failed \(count)× with \(error)") }
        for line in pauses.summary(at: Date.now.timeIntervalSince(start)) { print("MEASURE \(line)") }
    }

    /// The plugin as it is, with requests sent to the console's connector instead of its local address.
    private func plugin() async throws -> UniFiPlugin {
        let prefix = try await connectorPath()
        let transport: Transport = { request in
            var request = request
            guard var components = request.url.flatMap({ URLComponents(url: $0, resolvingAgainstBaseURL: true) })
            else { throw URLError(.badURL) }
            components.percentEncodedPath = prefix + components.percentEncodedPath
            request.url = components.url
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            return (data, response)
        }
        return try #require(UniFiPlugin(signIn: ["address": CloudAccount.host, "apiKey": account.key], transport: transport))
    }

    /// `/v1/connector/consoles/<id>` of the console in `UNIFI_CLOUD_CONSOLE`, or of the only console of the account.
    private func connectorPath() async throws -> String {
        var request = URLRequest(url: try #require(URL(string: "https://\(CloudAccount.host)/v1/hosts")))
        request.setValue(account.key, forHTTPHeaderField: "X-API-Key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, _) = try await URLSession.shared.data(for: request)
        let consoles = try JSONDecoder().decode(Hosts.self, from: data).data.filter { $0.type == "console" }
        print("MEASURE consoles in the account: \(consoles.count)")
        let console = try #require(
            account.console.map { id in consoles.first { $0.id == id } } ?? (consoles.count == 1 ? consoles.first : nil),
            "Set UNIFI_CLOUD_CONSOLE to the ID of one console.")
        let id = try #require(console.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed))
        return "/v1/connector/consoles/\(id)"
    }
}

private struct Hosts: Decodable {
    struct Host: Decodable {
        let id: String
        let type: String
    }

    let data: [Host]
}

private struct CloudAccount {
    static let host = "api.ui.com"

    let key: String
    let console: String?
    let seconds: TimeInterval

    /// `nil` without a key, and always in GitHub Actions.
    static let current: CloudAccount? = {
        let environment = ProcessInfo.processInfo.environment
        guard environment["GITHUB_ACTIONS"] == nil, let key = environment["UNIFI_CLOUD_KEY"] else { return nil }
        return CloudAccount(
            key: key, console: environment["UNIFI_CLOUD_CONSOLE"],
            seconds: environment["UNIFI_CLOUD_SECONDS"].flatMap(TimeInterval.init) ?? 60)
    }()
}
