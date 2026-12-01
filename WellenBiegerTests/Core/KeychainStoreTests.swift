import Foundation
import Testing
@testable import WellenBieger

struct KeychainStoreTests {
    @Test func savesUpdatesAndDeletes() throws {
        let store = KeychainStore(service: "com.appbieger.WellenBieger.tests", account: UUID().uuidString)
        defer { try? store.delete() }
        #expect(try store.load() == nil)

        let first = Credentials(values: ["address": "console.test", "apiKey": "key"])
        try store.save(first)
        #expect(try store.load() == first)

        let second = Credentials(values: ["address": "other.test"], confirmedFingerprint: "AA")
        try store.save(second)
        #expect(try store.load() == second)

        try store.delete()
        try store.delete()
        #expect(try store.load() == nil)
    }
}
