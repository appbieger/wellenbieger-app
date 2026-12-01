import Foundation
import os
import Testing
@testable import WellenBieger

@MainActor
struct AppSessionTests {
    private let settings = AppSettings(defaults: UserDefaults(suiteName: UUID().uuidString)!)
    private let store = MemoryStore()
    private let values = ["address": "console.test", "apiKey": "key"]

    @Test func isNotSetUpWithoutCredentials() {
        let session = session()
        session.start()
        #expect(session.monitor == nil)
        #expect(session.credentials == nil)
    }

    @Test func startsWithStoredCredentialsAndScale() {
        store.content.withLock { $0 = Credentials(values: values) }
        settings.downloadMegabits = 100
        settings.uploadMegabits = 40
        let session = session()
        session.start()
        #expect(session.monitor?.isDemo == false)
        #expect(session.monitor?.scale == settings.scale)

        settings.uploadMegabits = 50
        session.applyScale()
        #expect(session.monitor?.scale?.upload == 50_000_000)
        session.stop()
    }

    @Test func demoDoesNotReadTheKeychainAndKeepsItsScale() {
        store.fails.withLock { $0 = true }
        settings.isDemo = true
        let session = session()
        session.start()
        session.applyScale()
        #expect(session.monitor?.isDemo == true)
        #expect(session.monitor?.scale != nil)
        #expect(!session.keychainFailed)

        store.fails.withLock { $0 = false }
        session.isDemo = false
        #expect(session.monitor == nil)
        #expect(!settings.isDemo)
    }

    @Test func connectStoresValidValues() {
        let session = session()
        #expect(session.connect(with: values))
        #expect(store.content.withLock { $0 } == Credentials(values: values))
        #expect(session.monitor != nil)
        session.stop()
    }

    @Test func connectRejectsInvalidValues() {
        let session = session()
        #expect(!session.connect(with: ["address": "http://console.test", "apiKey": "key"]))
        #expect(!session.connect(with: ["address": "console.test", "apiKey": ""]))
        #expect(store.content.withLock { $0 } == nil)
        #expect(session.monitor == nil)
        #expect(!session.keychainFailed)
    }

    @Test func untrustedCertificateNeedsConfirmation() async {
        let session = session()
        #expect(session.connect(with: values))
        _ = await session.monitor?.poll()
        #expect(session.fingerprintToConfirm == "AA")

        session.confirmCertificate("AA")
        #expect(store.content.withLock { $0 }?.confirmedFingerprint == "AA")
        _ = await session.monitor?.poll()
        #expect(session.fingerprintToConfirm == nil)
        #expect(session.monitor?.connection.state == .connected)
        session.stop()
    }

    @Test func confirmedCertificateEndsWithTheSignIn() {
        let session = session()
        _ = session.connect(with: values)
        session.confirmCertificate("AA")
        _ = session.connect(with: values)
        #expect(session.credentials?.confirmedFingerprint == "AA")
        _ = session.connect(with: ["address": "other.test", "apiKey": "key"])
        #expect(session.credentials?.confirmedFingerprint == nil)
        session.stop()
    }

    @Test func removeConnectionDeletesCredentials() {
        let session = session()
        _ = session.connect(with: values)
        session.removeConnection()
        #expect(store.content.withLock { $0 } == nil)
        #expect(session.credentials == nil)
        #expect(session.monitor == nil)
    }

    @Test func eachPluginKeepsItsOwnCredentials() {
        let stores = [PluginKind.unifi: MemoryStore(), .fritzbox: MemoryStore()]
        let session = AppSession(settings: settings, makeStore: { stores[$0]! }) { $0.makePlugin($1) }
        #expect(session.plugin == .unifi)
        #expect(session.connect(with: values))
        session.plugin = .fritzbox
        #expect(session.credentials == nil)
        #expect(session.monitor == nil)
        let box = ["address": "box.test"]
        #expect(session.connect(with: box))
        #expect(stores[.fritzbox]!.content.withLock { $0 }?.values == box)
        #expect(session.monitor?.connection.pluginID == FritzBoxPlugin.id)

        session.plugin = .unifi
        #expect(session.credentials?.values == values)
        session.removeConnection()
        #expect(stores[.fritzbox]!.content.withLock { $0 } != nil)
        session.stop()
    }

    @Test func pluginChoiceIsStored() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        #expect(AppSettings(defaults: defaults).plugin == .unifi)
        AppSettings(defaults: defaults).plugin = .fritzbox
        #expect(AppSettings(defaults: defaults).plugin == .fritzbox)
        defaults.set("gone", forKey: "plugin")
        #expect(AppSettings(defaults: defaults).plugin == .unifi)
    }

    @Test func keychainFailureIsReported() {
        store.fails.withLock { $0 = true }
        let session = session()
        session.start()
        #expect(session.keychainFailed)
        #expect(!session.connect(with: values))
        #expect(session.monitor == nil)

        store.fails.withLock { $0 = false }
        #expect(session.connect(with: values))
        #expect(!session.keychainFailed)
        session.stop()
    }

    /// A console that answers only after its certificate AA was confirmed.
    private func session() -> AppSession {
        AppSession(settings: settings, makeStore: { [store] _ in store }) { _, credentials in
            UniFiPlugin(signIn: credentials.values) { request in
                guard credentials.confirmedFingerprint == "AA" else {
                    throw PluginError.untrustedCertificate(fingerprint: "AA")
                }
                // Fits every request of the plugin.
                let body = #"""
                    {"data": [{"id": "11111111-1111-1111-1111-111111111111", "internalReference": "default",
                               "model": "UDM Pro", "features": ["gateway"]}],
                     "uplink": {"rxRateBps": 8, "txRateBps": 16}}
                    """#
                return (Data(body.utf8), HTTPURLResponse(
                    url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
            }
        }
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
