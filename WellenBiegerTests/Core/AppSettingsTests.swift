import Foundation
import Testing
@testable import WellenBieger

@MainActor
struct AppSettingsTests {
    private let defaults = UserDefaults(suiteName: UUID().uuidString)!

    @Test func startsEmptyAndKeepsValues() {
        let settings = AppSettings(defaults: defaults)
        #expect(settings.connections == nil)

        let connection = ConnectionSettings(
            id: "a", plugin: .fritzbox, name: "Home", downloadMegabits: 250, uploadMegabits: 40.5, isInMenuBar: false)
        settings.connections = [connection]

        let reloaded = AppSettings(defaults: defaults)
        #expect(reloaded.connections == [connection])
        #expect(reloaded.connections?.first?.scale == Bandwidth(download: 250_000_000, upload: 40_500_000))

        reloaded.connections = []
        #expect(AppSettings(defaults: defaults).connections == [])
    }

    @Test(arguments: [(250, nil), (nil, 40), (0, 40), (250, -1)] as [(Double?, Double?)])
    func scaleNeedsTwoValidValues(download: Double?, upload: Double?) {
        let connection = ConnectionSettings(
            id: "a", plugin: .unifi, name: "", downloadMegabits: download, uploadMegabits: upload)
        #expect(connection.scale == nil)
    }

    @Test func formerDemoModeBecomesAConnectionOnce() {
        defaults.set(true, forKey: "isDemo")
        defaults.set(100.0, forKey: "scaleDownload")
        let settings = AppSettings(defaults: defaults)
        settings.adopt([])
        #expect(settings.connections?.map(\.plugin) == [.demo])
        #expect(settings.connections?.first?.downloadMegabits == nil)
        #expect(defaults.object(forKey: "isDemo") == nil)
    }

    @Test(arguments: [
        ([.unifi, .fritzbox], [100, nil]), ([.unifi], [100]), ([.fritzbox], [100]), ([], []),
    ] as [([PluginKind], [Double?])])
    func adoptsTheFormerScale(plugins: [PluginKind], download: [Double?]) {
        defaults.set(100.0, forKey: "scaleDownload")
        defaults.set(50.0, forKey: "scaleUpload")
        let settings = AppSettings(defaults: defaults)
        settings.adopt(plugins)
        #expect(settings.connections?.map(\.downloadMegabits) == download)
        #expect(settings.connections?.map(\.id) == plugins.map(\.rawValue))
        #expect(settings.connections?.allSatisfy(\.isInMenuBar) == true)
        #expect(AppSettings(defaults: defaults).connections == settings.connections)
    }
}
