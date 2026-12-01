import Foundation
import Testing
@testable import WellenBieger

@MainActor
struct AppSettingsTests {
    private let defaults = UserDefaults(suiteName: UUID().uuidString)!

    @Test func startsEmptyAndKeepsValues() {
        let settings = AppSettings(defaults: defaults)
        #expect(!settings.isDemo)
        #expect(settings.scale == nil)

        settings.isDemo = true
        settings.downloadMegabits = 250
        settings.uploadMegabits = 40.5

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.isDemo)
        #expect(reloaded.scale == Bandwidth(download: 250_000_000, upload: 40_500_000))

        reloaded.uploadMegabits = nil
        #expect(AppSettings(defaults: defaults).uploadMegabits == nil)
    }

    @Test(arguments: [(250, nil), (nil, 40), (0, 40), (250, -1)] as [(Double?, Double?)])
    func scaleNeedsTwoValidValues(download: Double?, upload: Double?) {
        let settings = AppSettings(defaults: defaults)
        settings.downloadMegabits = download
        settings.uploadMegabits = upload
        #expect(settings.scale == nil)
    }
}
