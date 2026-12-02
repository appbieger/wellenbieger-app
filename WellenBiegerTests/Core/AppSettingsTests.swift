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

    @Test func menuBarLabelIsTrimmedAndShort() throws {
        var connection = ConnectionSettings(id: "a", plugin: .fritzbox, name: "")
        #expect(connection.menuBarLabel == nil)
        connection.shortLabel = "  "
        #expect(connection.menuBarLabel == nil)
        connection.shortLabel = " Fiber "
        #expect(connection.menuBarLabel == "Fibe")

        // Saved before the label existed.
        let old = #"{"id":"b","plugin":"unifi","name":"","isInMenuBar":true}"#
        #expect(try JSONDecoder().decode(ConnectionSettings.self, from: Data(old.utf8)).menuBarLabel == nil)
    }

    @Test func automaticScaleIgnoresTheValues() throws {
        var connection = ConnectionSettings(
            id: "a", plugin: .fritzbox, name: "", downloadMegabits: 250, uploadMegabits: 40)
        #expect(connection.isScaleManual)
        connection.isScaleManual = false
        #expect(connection.scale == nil)
        connection.isScaleManual = true
        #expect(connection.scale == Bandwidth(download: 250_000_000, upload: 40_000_000))

        // Saved before the switch existed.
        let old = #"{"id":"b","plugin":"unifi","name":"","isInMenuBar":true}"#
        let decoded = try JSONDecoder().decode(ConnectionSettings.self, from: Data(old.utf8))
        #expect(!decoded.isScaleManual)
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
