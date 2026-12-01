import CryptoKit
import Foundation
import Testing
@testable import WellenBieger

/// Runs the UniFi plugin against a real console (ADR 0012). Run it with `scripts/test-unifi-device.sh`.
/// The output contains no addresses, keys, or fingerprints.
@Suite(.serialized, .enabled(if: Device.unifi != nil, "Set UNIFI_HOST and UNIFI_API_KEY."))
struct UniFiDeviceTests {
    private let device: Device

    init() throws {
        device = try #require(Device.unifi)
    }

    @Test func certificateNeedsConfirmation() async throws {
        for fingerprint in [nil, "00"] {
            let plugin = try plugin(fingerprint: fingerprint)
            await #expect(throws: PluginError.untrustedCertificate(fingerprint: device.fingerprint)) {
                try await plugin.signIn()
            }
        }
    }

    @Test func signInFindsTheMainWAN() async throws {
        let connection = Connection(id: UUID(), pluginID: UniFiPlugin.id, tree: try await plugin().signIn())
        #expect(connection.automaticStream?.id == "wan")
    }

    @Test func readingsGiveSamples() async throws {
        let plugin = try plugin()
        var calculator = RateCalculator(pointOfView: .internetLine)
        var samples = 0
        for _ in 0..<5 {
            if calculator.sample(for: try await plugin.reading(of: "wan")) != nil { samples += 1 }
            try await Task.sleep(for: .seconds(1))
        }
        // The first counter reading gives no sample.
        #expect(samples >= 4)
    }

    @Test func invalidKeyIsUnauthorized() async throws {
        let plugin = try plugin(apiKey: "invalid")
        await #expect(throws: PluginError.unauthorized) { try await plugin.signIn() }
    }

    /// Not a test of correctness: it prints how often the console updates its values.
    @Test func measureUpdateRate() async throws {
        let plugin = try plugin()
        var changes = ChangeTimes<Reading.Value>()
        var durations: [TimeInterval] = []
        var failures = 0
        let end = Date.now.addingTimeInterval(device.seconds)
        while Date.now < end {
            let start = Date.now
            do {
                let reading = try await plugin.reading(of: "wan")
                durations.append(Date.now.timeIntervalSince(start))
                changes.add(reading.value, at: reading.date)
                if durations.count == 1 {
                    if case .rate = reading.value { print("MEASURE source: rate field") } else {
                        print("MEASURE source: counters")
                    }
                }
            } catch where error.connectionState == .unauthorized {
                // More requests could lock the sender out.
                throw error
            } catch {
                failures += 1
            }
            try await Task.sleep(for: .milliseconds(250))
        }
        try #require(!durations.isEmpty)
        print("MEASURE readings: \(durations.count), failures: \(failures)")
        print("MEASURE request time: \(Self.summary(durations))")
        print("MEASURE values changed: \(changes.count) times")
        print("MEASURE time between changes: \(Self.summary(changes.intervals))")
    }

    /// Not a test of correctness: it prints the rate field and the gateway's counters side by side. Run it with traffic.
    @Test func compareRateFieldWithCounters() async throws {
        let rates = try plugin()
        let counters = try countersOnly()
        var rateCalculator = RateCalculator(pointOfView: .internetLine)
        var counterCalculator = RateCalculator(pointOfView: .internetLine)
        var rateSamples: [Sample] = []
        var counterSamples: [Sample] = []
        var counterChanges = ChangeTimes<Reading.Value>()
        var counterDurations: [TimeInterval] = []
        let start = Date.now
        while Date.now.timeIntervalSince(start) < device.seconds {
            let rate = rateCalculator.sample(for: try await rates.reading(of: "wan"))
            let before = Date.now
            let reading = try await counters.reading(of: "wan")
            counterDurations.append(Date.now.timeIntervalSince(before))
            counterChanges.add(reading.value, at: reading.date)
            let counter = counterCalculator.sample(for: reading)
            if let rate { rateSamples.append(rate) }
            if let counter { counterSamples.append(counter) }
            print("MEASURE \(Self.text(Date.now.timeIntervalSince(start))) s: "
                + "rate field \(Self.text(rate)), counters \(Self.text(counter))")
            try await Task.sleep(for: .seconds(1))
        }
        print("MEASURE average: rate field \(Self.average(rateSamples)), counters \(Self.average(counterSamples))")
        print("MEASURE counter request time: \(Self.summary(counterDurations))")
        print("MEASURE time between counter changes: \(Self.summary(counterChanges.intervals))")
    }

    /// Not a test of correctness: it prints whether the console updates faster while its event stream is open.
    /// Close the console's web interface everywhere before you run it.
    @Test func compareWithOpenEventStream() async throws {
        try await printChanges("without event stream")
        let stream = try EventStream(device: device)
        await stream.open()
        try await printChanges("with event stream")
        print("MEASURE event stream: \(await stream.close())")
        try await printChanges("after event stream")
    }

    /// Not a test of correctness: it prints when the legacy API and the official API stand still, and whether they agree.
    @Test func watchLegacyAndOfficialAPI() async throws {
        let legacy = try plugin()
        let official = try await OfficialAPI(device: device)
        var pauses = (legacy: PauseLog("legacy API"), official: PauseLog("official API"))
        var sums = (legacy: Sample(date: .now, download: 0, upload: 0), official: Sample(date: .now, download: 0, upload: 0))
        var rounds = 0
        var failures = 0
        let start = Date.now
        while Date.now.timeIntervalSince(start) < device.seconds {
            do {
                var calculator = RateCalculator(pointOfView: .internetLine)
                let first = calculator.sample(for: try await legacy.reading(of: "wan"))
                let second = try await official.sample()
                let seconds = Date.now.timeIntervalSince(start)
                guard let first else { continue }
                pauses.legacy.add(first, at: seconds)
                pauses.official.add(second, at: seconds)
                sums.legacy = Self.sum(sums.legacy, first)
                sums.official = Self.sum(sums.official, second)
                rounds += 1
                if rounds % 10 == 1 {
                    print("MEASURE \(Self.text(seconds)) s: legacy \(Self.text(first)), official \(Self.text(second))")
                }
            } catch let error as PluginError where error.connectionState == .unauthorized {
                throw error
            } catch {
                failures += 1
            }
            try await Task.sleep(for: .seconds(1))
        }
        let end = Date.now.timeIntervalSince(start)
        for line in pauses.legacy.summary(at: end) + pauses.official.summary(at: end) { print("MEASURE \(line)") }
        print("MEASURE average: legacy \(Self.text(Self.divide(sums.legacy, by: rounds))), "
            + "official \(Self.text(Self.divide(sums.official, by: rounds))), failures: \(failures)")
    }

    private static func sum(_ first: Sample, _ second: Sample) -> Sample {
        Sample(date: .now, download: first.download + second.download, upload: first.upload + second.upload)
    }

    private static func divide(_ sample: Sample, by count: Int) -> Sample {
        let count = Double(max(count, 1))
        return Sample(date: .now, download: sample.download / count, upload: sample.upload / count)
    }

    private func printChanges(_ phase: String) async throws {
        let plugin = try plugin()
        var changes = ChangeTimes<Reading.Value>()
        let start = Date.now
        var lastChange = start
        var longest: TimeInterval = 0
        while Date.now.timeIntervalSince(start) < device.seconds {
            let count = changes.count
            changes.add(try await plugin.reading(of: "wan").value, at: .now)
            if changes.count > count { lastChange = .now }
            longest = max(longest, Date.now.timeIntervalSince(lastChange))
            try await Task.sleep(for: .milliseconds(500))
        }
        print("MEASURE \(phase): \(changes.count) changes, longest time without a change \(Self.text(longest)) s")
    }

    private static func text(_ value: Double) -> String { String(format: "%.2f", value) }

    private static func text(_ sample: Sample?) -> String {
        guard let sample else { return "none" }
        return "↓ \(text(sample.download / 1_000_000)) ↑ \(text(sample.upload / 1_000_000)) Mbit/s"
    }

    private static func average(_ samples: [Sample]) -> String {
        guard !samples.isEmpty else { return "none" }
        let count = Double(samples.count)
        return text(Sample(
            date: .now, download: samples.map(\.download).reduce(0, +) / count,
            upload: samples.map(\.upload).reduce(0, +) / count))
    }

    /// Hides the rate field, so that the plugin falls back to the counters.
    private func countersOnly() throws -> UniFiPlugin {
        let network = NetworkTransport(
            host: try #require(UniFiPlugin.baseURL(address: device.address)?.host()),
            confirmedFingerprint: device.fingerprint)
        return try #require(UniFiPlugin(signIn: ["address": device.address, "apiKey": device.apiKey]) { request in
            guard let url = request.url, url.path().hasSuffix("stat/health"),
                let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
            else { return try await network.send(request) }
            return (Data(#"{"data": []}"#.utf8), response)
        })
    }

    private static func summary(_ values: [TimeInterval]) -> String {
        guard !values.isEmpty else { return "none" }
        let sorted = values.sorted()
        func text(_ value: TimeInterval) -> String { String(format: "%.2f s", value) }
        return "median \(text(sorted[sorted.count / 2])), min \(text(sorted[0])), max \(text(sorted[sorted.count - 1]))"
    }

    private func plugin(apiKey: String? = nil) throws -> UniFiPlugin {
        try plugin(fingerprint: device.fingerprint, apiKey: apiKey)
    }

    private func plugin(fingerprint: String?, apiKey: String? = nil) throws -> UniFiPlugin {
        try #require(UniFiPlugin(credentials: Credentials(
            values: ["address": device.address, "apiKey": apiKey ?? device.apiKey],
            confirmedFingerprint: fingerprint)))
    }
}

/// When a source stood still for more than three seconds.
struct PauseLog {
    private let name: String
    private var last: (download: Double, upload: Double, changed: TimeInterval)?
    private var pauses: [(from: TimeInterval, length: TimeInterval)] = []
    private var changes = 0

    init(_ name: String) { self.name = name }

    mutating func add(_ sample: Sample, at seconds: TimeInterval) {
        guard let last else {
            self.last = (sample.download, sample.upload, seconds)
            return
        }
        guard (last.download, last.upload) != (sample.download, sample.upload) else { return }
        changes += 1
        note(last.changed, until: seconds)
        self.last = (sample.download, sample.upload, seconds)
    }

    func summary(at end: TimeInterval) -> [String] {
        var log = self
        if let last { log.note(last.changed, until: end) }
        let total = log.pauses.map(\.length).reduce(0, +)
        return log.pauses.map { String(format: "%@ stood still from %.0f s for %.0f s", name, $0.from, $0.length) }
            + [String(format: "%@: %d changes, %.0f of %.0f s in pauses", name, changes, total, end)]
    }

    private mutating func note(_ from: TimeInterval, until seconds: TimeInterval) {
        if seconds - from > 3 { pauses.append((from, seconds - from)) }
    }
}

/// The documented Network Integration API, only for this comparison.
private struct OfficialAPI {
    private struct Page<Entry: Decodable>: Decodable { let data: [Entry] }
    private struct Site: Decodable { let id: String }
    private struct Gateway: Decodable { let id: String; let model: String }
    private struct Statistics: Decodable {
        struct Uplink: Decodable { let txRateBps: Double; let rxRateBps: Double }
        let uplink: Uplink
    }

    private let device: Device
    private let network: NetworkTransport
    private var path = ""

    init(device: Device) async throws {
        self.device = device
        network = NetworkTransport(
            host: try #require(UniFiPlugin.baseURL(address: device.address)?.host()),
            confirmedFingerprint: device.fingerprint)
        let sites = try await get("sites", as: Page<Site>.self).data
        let site = try #require(sites.first, "The official API has no site.")
        let devices = try await get("sites/\(site.id)/devices", as: Page<Gateway>.self).data
        let gateway = try #require(
            devices.first { model in ["UDM", "UDR", "UCG", "UXG", "USG", "Dream"].contains { model.model.contains($0) } },
            "The official API has no gateway.")
        path = "sites/\(site.id)/devices/\(gateway.id)/statistics/latest"
    }

    func sample() async throws -> Sample {
        let uplink = try await get(path, as: Statistics.self).uplink
        return Sample(date: .now, download: uplink.rxRateBps, upload: uplink.txRateBps)
    }

    private func get<Value: Decodable>(_ path: String, as type: Value.Type) async throws -> Value {
        let url = try #require(URL(string: "https://\(device.address)/proxy/network/integration/v1/\(path)"))
        var request = URLRequest(url: url)
        request.setValue(device.apiKey, forHTTPHeaderField: "X-API-Key")
        let (data, response) = try await network.send(request)
        if let error = PluginError(response: response) { throw error }
        return try JSONDecoder().decode(type, from: data)
    }
}

/// Listens to the console's events, as its web interface does. Sends nothing and keeps only the kinds of events.
private actor EventStream {
    private let task: URLSessionWebSocketTask
    private let session: URLSession
    private var kinds: [String: Int] = [:]
    private var failure: String?
    private var listening: Task<Void, Never>?

    init(device: Device) throws {
        var request = URLRequest(url: try #require(URL(
            string: "wss://\(device.address)/proxy/network/wss/s/default/events")))
        request.setValue(device.apiKey, forHTTPHeaderField: "X-API-Key")
        session = URLSession(
            configuration: .ephemeral, delegate: PinnedCertificate(fingerprint: device.fingerprint),
            delegateQueue: nil)
        task = session.webSocketTask(with: request)
        task.maximumMessageSize = 16 * 1_024 * 1_024
    }

    func open() {
        task.resume()
        listening = Task {
            do {
                while !Task.isCancelled { add(try await task.receive()) }
            } catch {
                fail(error)
            }
        }
    }

    func close() -> String {
        listening?.cancel()
        let status = (task.response as? HTTPURLResponse)?.statusCode.description ?? "none"
        task.cancel(with: .normalClosure, reason: nil)
        session.invalidateAndCancel()
        let events = kinds.sorted { $0.value > $1.value }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
        return "HTTP status \(status), events: \(events.isEmpty ? "none" : events), error: \(failure ?? "none")"
    }

    private func add(_ message: URLSessionWebSocketTask.Message) {
        let data = switch message {
        case .string(let text): Data(text.utf8)
        case .data(let data): data
        @unknown default: Data()
        }
        let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let kind = (object?["meta"] as? [String: Any])?["message"] as? String ?? "unknown"
        kinds[kind, default: 0] += 1
    }

    private func fail(_ error: any Error) {
        guard failure == nil else { return }
        let error = error as NSError
        failure = "\(error.domain) \(error.code)"
    }

    private final class PinnedCertificate: NSObject, URLSessionDelegate {
        private let fingerprint: String

        init(fingerprint: String) { self.fingerprint = fingerprint }

        func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge)
            async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
            guard let trust = challenge.protectionSpace.serverTrust,
                let certificate = (SecTrustCopyCertificateChain(trust) as? [SecCertificate])?.first
            else { return (.cancelAuthenticationChallenge, nil) }
            let actual = SHA256.hash(data: SecCertificateCopyData(certificate) as Data)
                .map { String(format: "%02X", $0) }
                .joined(separator: ":")
            guard actual == fingerprint else { return (.cancelAuthenticationChallenge, nil) }
            return (.useCredential, URLCredential(trust: trust))
        }
    }
}

struct PauseLogTests {
    @Test func notesOnlyLongPauses() {
        var log = PauseLog("source")
        for (second, value) in [(0.0, 1.0), (2, 2), (3, 2), (9, 3), (10, 4)] {
            log.add(Sample(date: .now, download: value, upload: 0), at: second)
        }
        #expect(log.summary(at: 15) == [
            "source stood still from 2 s for 7 s", "source stood still from 10 s for 5 s",
            "source: 3 changes, 12 of 15 s in pauses",
        ])
    }
}

struct ChangeTimesTests {
    @Test func countsOnlyChanges() {
        var changes = ChangeTimes<Int>()
        for (second, value) in [(0, 1), (1, 1), (2, 5), (3, 5), (5, 1)] {
            changes.add(value, at: Date(timeIntervalSinceReferenceDate: Double(second)))
        }
        #expect(changes.count == 2)
        // The time before the first change is unknown.
        #expect(changes.intervals == [3])
    }
}

/// When a polled value changed.
struct ChangeTimes<Value: Equatable> {
    private var last: Value?
    private var dates: [Date] = []

    var count: Int { dates.count }
    var intervals: [TimeInterval] { zip(dates.dropFirst(), dates).map { $0.timeIntervalSince($1) } }

    mutating func add(_ value: Value, at date: Date) {
        if let last, last != value { dates.append(date) }
        last = value
    }
}

struct Device {
    let address: String
    let apiKey: String
    let fingerprint: String
    let seconds: TimeInterval

    /// `nil` without a device, and always in GitHub Actions.
    static let unifi: Device? = {
        let environment = ProcessInfo.processInfo.environment
        guard environment["GITHUB_ACTIONS"] == nil, let address = environment["UNIFI_HOST"],
            let apiKey = environment["UNIFI_API_KEY"], let fingerprint = environment["UNIFI_FINGERPRINT"]
        else { return nil }
        return Device(
            address: address, apiKey: apiKey, fingerprint: fingerprint,
            seconds: environment["UNIFI_SECONDS"].flatMap(TimeInterval.init) ?? 60)
    }()
}
