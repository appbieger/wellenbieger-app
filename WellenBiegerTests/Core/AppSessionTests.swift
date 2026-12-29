import Foundation
import os
import Testing
@testable import WellenBieger

@MainActor
struct AppSessionTests {
    private let defaults = UserDefaults(suiteName: UUID().uuidString)!
    private let stores = Stores()
    private let values = ["address": "console.test", "apiKey": "key"]
    private let box = ["address": "box.test"]

    @Test func isNotSetUpWithoutCredentials() {
        let session = session()
        session.start()
        #expect(session.charts.isEmpty)
        #expect(session.settings.connections == [])
        #expect(session.isFirstStart)

        // The next start isn't the first, even if the user hasn't added anything.
        let restarted = self.session()
        restarted.start()
        #expect(!restarted.isFirstStart)
    }

    @Test func takesOverFormerConnectionsWithoutMovingThem() {
        stores["unifi"].content.withLock { $0 = Credentials(values: values, confirmedFingerprint: "AA") }
        stores["fritzbox"].content.withLock { $0 = Credentials(values: box) }
        defaults.set(100.0, forKey: "scaleDownload")
        defaults.set(40.0, forKey: "scaleUpload")
        let session = session()
        session.start()
        #expect(session.charts.map(\.id) == ["unifi", "fritzbox"])
        #expect(session.charts.map(\.name) == ["UniFi", "FRITZ!Box"])
        #expect(!session.isFirstStart)
        #expect(session.connections.first?.credentials?.confirmedFingerprint == "AA")
        #expect(session.charts[0].monitor.scale == Bandwidth(download: 100_000_000, upload: 40_000_000))
        #expect(session.charts[1].monitor.scale == nil)
        #expect(stores["unifi"].content.withLock { $0 }?.values == values)
        session.stop()
    }

    @Test func failedTakeoverIsRepeatedAndHidesNothing() {
        stores["unifi"].content.withLock { $0 = Credentials(values: values) }
        stores["fritzbox"].fails.withLock { $0 = true }
        let session = session()
        session.start()
        #expect(session.keychainFailed)
        #expect(!session.isFirstStart)
        #expect(session.settings.connections == nil)
        // A new list would hide the former connection.
        #expect(session.add(.unifi) == nil)
        #expect(session.settings.connections == nil)

        stores["fritzbox"].fails.withLock { $0 = false }
        session.start()
        #expect(!session.keychainFailed)
        #expect(session.charts.map(\.id) == ["unifi"])
        session.stop()
    }

    @Test func connectionsRunInParallelWithTheirOwnCredentials() async throws {
        let session = session()
        session.start()
        let unifi = try #require(session.add(.unifi))
        let second = try #require(session.add(.unifi))
        let fritzBox = try #require(session.add(.fritzbox))
        #expect(session.connections.map(\.settings.name) == ["UniFi", "UniFi 2", "FRITZ!Box"])
        #expect(Set(session.connections.map(\.id)).count == 3)
        // Nothing is shown before the sign-in.
        #expect(session.charts.isEmpty)

        #expect(unifi.connect(with: values))
        #expect(fritzBox.connect(with: box))
        #expect(session.charts.map(\.id) == [unifi.id, fritzBox.id])
        #expect(stores[unifi.id].content.withLock { $0 }?.values == values)
        #expect(stores[fritzBox.id].content.withLock { $0 }?.values == box)
        #expect(stores[second.id].content.withLock { $0 } == nil)

        // The problem of one connection doesn't touch the other.
        unifi.confirmCertificate("AA")
        _ = await unifi.monitor?.poll()
        _ = await fritzBox.monitor?.poll()
        #expect(unifi.monitor?.connection.state == .connected)
        #expect(fritzBox.fingerprintToConfirm == "AA")
        session.stop()
    }

    @Test func listSurvivesARestart() throws {
        let session = session()
        session.start()
        let unifi = try #require(session.add(.unifi))
        #expect(unifi.connect(with: values))
        unifi.settings.name = "Home"
        unifi.settings.isInMenuBar = false
        session.stop()

        let restarted = self.session()
        restarted.start()
        #expect(restarted.charts.map(\.name) == ["Home"])
        #expect(restarted.charts.map(\.isInMenuBar) == [false])
        restarted.stop()
    }

    @Test func scaleBelongsToOneConnection() throws {
        let session = session()
        session.start()
        let first = try #require(session.add(.unifi))
        let second = try #require(session.add(.unifi))
        #expect(first.connect(with: values) && second.connect(with: values))
        first.settings.downloadMegabits = 100
        first.settings.uploadMegabits = 50
        #expect(first.monitor?.scale == Bandwidth(download: 100_000_000, upload: 50_000_000))
        #expect(second.monitor?.scale == nil)
        session.stop()
    }

    @Test func resetDeletesEveryConnectionAndItsCredentials() throws {
        let session = session()
        session.start()
        let first = try #require(session.add(.unifi))
        let second = try #require(session.add(.fritzbox))
        #expect(first.connect(with: values) && second.connect(with: box))

        stores[second.id].fails.withLock { $0 = true }
        #expect(!session.reset())
        #expect(session.connections.map(\.id) == [second.id])

        stores[second.id].fails.withLock { $0 = false }
        #expect(session.reset())
        #expect(session.connections.isEmpty)
        #expect(session.settings.connections == [])
        #expect(stores[first.id].content.withLock { $0 } == nil)
        #expect(stores[second.id].content.withLock { $0 } == nil)
        session.stop()
    }

    @Test func removingDeletesOnlyThatConnection() throws {
        let session = session()
        session.start()
        let first = try #require(session.add(.unifi))
        let second = try #require(session.add(.fritzbox))
        #expect(first.connect(with: values) && second.connect(with: box))

        stores[first.id].fails.withLock { $0 = true }
        session.remove(first)
        #expect(session.connections.count == 2)
        #expect(first.keychainFailed)
        #expect(first.monitor != nil)

        stores[first.id].fails.withLock { $0 = false }
        session.remove(first)
        #expect(session.connections.map(\.id) == [second.id])
        #expect(session.settings.connections?.map(\.id) == [second.id])
        #expect(stores[first.id].content.withLock { $0 } == nil)
        #expect(stores[second.id].content.withLock { $0 } != nil)
        session.stop()
    }

    @Test(arguments: [(0, 3, [1, 2, 0]), (2, 0, [2, 0, 1]), (1, 1, [0, 1, 2]), (0, 2, [1, 0, 2])])
    func movingChangesTheOrder(from: Int, to: Int, expected: [Int]) throws {
        let session = session()
        session.start()
        let ids = try (0..<3).map { _ in try #require(session.add(.unifi)).id }
        session.move(from: [from], to: to)
        #expect(session.connections.map(\.id) == expected.map { ids[$0] })
        #expect(session.settings.connections?.map(\.id) == expected.map { ids[$0] })
    }

    @Test func demoIsAConnectionWithoutTheKeychain() async throws {
        let session = session()
        session.start()
        let unifi = try #require(session.add(.unifi))
        #expect(unifi.connect(with: values))
        let demo = try #require(session.add(.demo))
        stores[demo.id].fails.withLock { $0 = true }
        // It runs at once, next to the real connection.
        #expect(session.charts.map(\.isDemo) == [false, true])
        #expect(!demo.keychainFailed)
        _ = await demo.monitor?.poll()
        #expect(demo.monitor?.connection.state == .connected)
        #expect(demo.monitor?.scale == Bandwidth(download: 25_000_000, upload: 25_000_000))
        session.stop()

        let restarted = self.session()
        restarted.start()
        #expect(restarted.charts.map(\.isDemo) == [false, true])
        let stored = try #require(restarted.connections.last)
        restarted.remove(stored)
        #expect(restarted.charts.map(\.isDemo) == [false])
        restarted.stop()
    }

    @Test func onlyARouterWithoutABandwidthStartsWithTheManualOne() throws {
        let session = session()
        session.start()
        let unifi = try #require(session.add(.unifi))
        let fritzBox = try #require(session.add(.fritzbox))
        #expect(unifi.settings.isScaleManual)
        #expect(!fritzBox.settings.isScaleManual)
        session.stop()
    }

    @Test func anotherCertificateThanTheConfirmedOneIsAChange() async throws {
        let session = session()
        session.start()
        let connection = try #require(session.add(.fritzbox))
        _ = connection.connect(with: box)
        _ = await connection.monitor?.poll()
        #expect(connection.fingerprintToConfirm == "AA")
        #expect(!connection.hasChangedCertificate)
        // The device shows AA, but BB was confirmed.
        connection.confirmCertificate("BB")
        _ = await connection.monitor?.poll()
        #expect(connection.fingerprintToConfirm == "AA")
        #expect(connection.hasChangedCertificate)
        session.stop()
    }

    @Test func lockedKeychainAtTheStartIsNotAnEmptyApp() throws {
        let first = session()
        first.start()
        let connection = try #require(first.add(.unifi))
        #expect(connection.connect(with: values))
        #expect(!first.isMissingCredentials)
        first.stop()

        stores[connection.id].fails.withLock { $0 = true }
        let restarted = session()
        restarted.start()
        #expect(restarted.charts.isEmpty)
        #expect(restarted.isMissingCredentials)

        stores[connection.id].fails.withLock { $0 = false }
        restarted.start()
        #expect(!restarted.isMissingCredentials)
        #expect(restarted.charts.count == 1)
        restarted.stop()
    }

    @Test func connectRejectsInvalidValues() throws {
        let session = session()
        session.start()
        let connection = try #require(session.add(.unifi))
        #expect(!connection.connect(with: ["address": "http://console.test", "apiKey": "key"]))
        #expect(!connection.connect(with: ["address": "console.test", "apiKey": ""]))
        #expect(stores[connection.id].content.withLock { $0 } == nil)
        #expect(connection.monitor == nil)
        #expect(!connection.keychainFailed)
    }

    @Test func confirmedCertificateBelongsToTheAddress() async throws {
        let session = session()
        session.start()
        let connection = try #require(session.add(.unifi))
        _ = connection.connect(with: values)
        connection.confirmCertificate("AA")
        _ = connection.connect(with: values)
        #expect(connection.credentials?.confirmedFingerprint == "AA")
        // A corrected key goes to the same device (ADR 0022).
        _ = connection.connect(with: ["address": "console.test", "apiKey": "corrected"])
        #expect(connection.credentials?.confirmedFingerprint == "AA")
        _ = await connection.monitor?.poll()
        #expect(connection.fingerprintToConfirm == nil)
        _ = connection.connect(with: ["address": "other.test", "apiKey": "corrected"])
        #expect(connection.credentials?.confirmedFingerprint == nil)
        session.stop()
    }

    @Test func restoreGoesBackToTheEarlierSignIn() throws {
        let session = session()
        session.start()
        let connection = try #require(session.add(.unifi))
        _ = connection.connect(with: values)
        connection.confirmCertificate("AA")
        let earlier = connection.credentials
        _ = connection.connect(with: ["address": "other.test", "apiKey": "key"])
        #expect(connection.restore(earlier))
        #expect(connection.credentials == earlier)
        #expect(stores[connection.id].content.withLock { $0 } == earlier)
        #expect(connection.restore(nil))
        #expect(connection.credentials == nil && connection.monitor == nil)
        session.stop()
    }

    @Test func confirmingRemembersTheKeyOfTheShownCertificate() async throws {
        let session = session()
        session.start()
        let connection = try #require(session.add(.fritzbox))
        _ = connection.connect(with: box)
        _ = await connection.monitor?.poll()
        connection.confirmCertificate("AA")
        #expect(connection.credentials?.confirmedPublicKey == "KEY")
        #expect(stores[connection.id].content.withLock { $0 }?.confirmedPublicKey == "KEY")
        _ = connection.connect(with: box)
        #expect(connection.credentials?.confirmedPublicKey == "KEY")
        _ = connection.connect(with: ["address": "other.test"])
        #expect(connection.credentials?.confirmedPublicKey == nil)
        // Another certificate than the one the monitor reports: its key is unknown.
        _ = await connection.monitor?.poll()
        connection.confirmCertificate("BB")
        #expect(connection.credentials?.confirmedFingerprint == "BB")
        #expect(connection.credentials?.confirmedPublicKey == nil)
        session.stop()
    }

    @Test func cancelKeepsACertificateConfirmedForTheSameAddress() throws {
        let session = session()
        session.start()
        let connection = try #require(session.add(.fritzbox))
        _ = connection.connect(with: box)
        let earlier = connection.credentials
        connection.confirmCertificate("AA")
        #expect(connection.restore(earlier))
        #expect(connection.credentials?.confirmedFingerprint == "AA")
        #expect(stores[connection.id].content.withLock { $0 }?.confirmedFingerprint == "AA")
        session.stop()
    }

    @Test func cancelTakesBackTheKeyButNotTheCertificate() throws {
        let session = session()
        session.start()
        let connection = try #require(session.add(.unifi))
        _ = connection.connect(with: values)
        let earlier = connection.credentials
        _ = connection.connect(with: ["address": "console.test", "apiKey": "other"])
        connection.confirmCertificate("AA")
        #expect(connection.restore(earlier))
        #expect(connection.credentials?.values == values)
        #expect(connection.credentials?.confirmedFingerprint == "AA")
        session.stop()
    }

    @Test func keychainFailureIsReportedPerConnection() throws {
        let session = session()
        session.start()
        let first = try #require(session.add(.unifi))
        let second = try #require(session.add(.unifi))
        stores[first.id].fails.withLock { $0 = true }
        #expect(!first.connect(with: values))
        #expect(first.keychainFailed)
        #expect(second.connect(with: values))
        #expect(!second.keychainFailed)

        stores[first.id].fails.withLock { $0 = false }
        #expect(first.connect(with: values))
        #expect(!first.keychainFailed)
        session.stop()
    }

    /// Devices that answer only after their certificate AA was confirmed.
    private func session() -> AppSession {
        AppSession(
            settings: AppSettings(defaults: defaults), makeStore: { [stores] in stores[$0] }
        ) { plugin, credentials in
            let transport: Transport = { request in
                guard credentials.confirmedFingerprint == "AA" else {
                    throw PluginError.untrustedCertificate(fingerprint: "AA", publicKey: "KEY")
                }
                // Fits every request of the UniFi plugin.
                let body = #"""
                    {"data": [{"id": "11111111-1111-1111-1111-111111111111", "internalReference": "default",
                               "model": "UDM Pro", "features": ["gateway"]}],
                     "uplink": {"rxRateBps": 8, "txRateBps": 16}}
                    """#
                return (Data(body.utf8), HTTPURLResponse(
                    url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
            return switch plugin {
            case .unifi: UniFiPlugin(signIn: credentials.values, transport: transport)
            case .fritzbox: FritzBoxPlugin(signIn: credentials.values, transport: transport)
            case .demo: DemoPlugin()
            }
        }
    }
}

@MainActor
private final class Stores {
    private var stores: [String: MemoryStore] = [:]

    subscript(id: String) -> MemoryStore {
        if let store = stores[id] { return store }
        let store = MemoryStore()
        stores[id] = store
        return store
    }
}

private final class MemoryStore: CredentialStore {
    let content = OSAllocatedUnfairLock<Credentials?>(initialState: nil)
    let fails = OSAllocatedUnfairLock(initialState: false)

    func load() throws -> Credentials? {
        try check()
        return content.withLock { $0 }
    }

    func save(_ credentials: Credentials) throws {
        try check()
        content.withLock { $0 = credentials }
    }

    func delete() throws {
        try check()
        content.withLock { $0 = nil }
    }

    private func check() throws {
        if fails.withLock({ $0 }) { throw KeychainStore.Failure(status: errSecInteractionNotAllowed) }
    }
}
