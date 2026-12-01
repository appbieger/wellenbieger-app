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
