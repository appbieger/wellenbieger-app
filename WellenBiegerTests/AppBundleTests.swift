import Foundation
import Testing

/// Guards the bundle settings the app depends on. The tests run inside the app, so `Bundle.main` is the app bundle.
struct AppBundleTests {
    @Test func appHasNoDockIcon() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "LSUIElement") as? Bool == true)
    }

    /// Only Apple's HTTPS and SHA-256, both exempt from export documentation.
    @Test func appDeclaresNoNonExemptEncryption() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption") as? Bool == false)
    }

    @Test func germanAndEnglishStringsHaveTheSameKeys() throws {
        let german = try strings(for: "de")
        let english = try strings(for: "en")
        #expect(!german.isEmpty)
        #expect(german.keys == english.keys)
    }

    private func strings(for language: String) throws -> [String: String] {
        let url = try #require(Bundle.main.url(
            forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: language))
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }
}
