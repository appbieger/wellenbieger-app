import AppKit
import SnapshotTesting
import SwiftUI
import XCTest
@testable import WellenBieger

@MainActor
final class ViewSnapshotTests: XCTestCase {
    private let end = Date(timeIntervalSinceReferenceDate: 25)

    func testPopoverConnected() throws {
        try assertSnapshots(popover(state: .connected))
    }

    func testPopoverUnreachable() throws {
        try assertSnapshots(popover(state: .unreachable))
    }

    func testPopoverStale() throws {
        try assertSnapshots(popover(state: .connected, isStale: true))
    }

    func testPopoverUnauthorized() throws {
        try assertSnapshots(popover(state: .unauthorized))
    }

    func testPopoverConnecting() throws {
        try assertSnapshots(popover(window: SampleWindow(), state: nil))
    }

    func testPopoverWithoutScale() throws {
        try assertSnapshots(popover(state: .connected, scale: nil))
    }

    func testMiniGraph() throws {
        try assertSnapshots(HStack {
            MiniGraph(segments: window.segments, scale: scale, end: end, isLive: true).frame(width: 40)
            MiniGraph(segments: window.segments, scale: scale, end: end, isLive: false).frame(width: 40)
        }.padding(4))
    }

    func testNotSetUp() throws {
        try assertSnapshots(NotSetUpView(connect: { _ in }, startDemo: {}))
    }

    func testPopoverSeveralConnections() throws {
        try assertSnapshots(PopoverContent(
            charts: [
                chart(id: "a", name: "UniFi", state: .connected),
                chart(id: "b", name: "FRITZ!Box", state: .unreachable, isDemo: false),
                chart(id: "c", name: "Demo", state: .connected, isDemo: true),
            ],
            openSettings: {}))
    }

    func testMenuBarTwoConnections() throws {
        let item = { (id: String, scale: Bandwidth?) in
            MenuBarGraphs.Item(
                id: id, label: id == "b" ? "LTE" : nil, segments: self.window.segments, scale: scale, end: self.end, isLive: scale != nil,
                download: "12,3", upload: "4,5")
        }
        try assertSnapshots(MenuBarGraphs(items: [item("a", scale), item("b", nil)]).padding(4))
    }

    func testMenuBarTwoConnectionsAsNumbers() throws {
        try assertSnapshots(MenuBarNumbers(items: [
            .init(id: "a", symbol: PluginKind.unifi.symbol, download: "12,3", upload: "4,5"),
            .init(id: "b", label: "LTE", symbol: PluginKind.fritzbox.symbol, download: "–", upload: "–"),
        ]).padding(4))
    }

    func testSettingsGeneral() throws {
        try assertSnapshots(GeneralSettings(session: session([])))
    }

    func testSettingsAbout() throws {
        try assertSnapshots(AboutSettings(version: "1.1 (1)"))
    }

    func testSettingsNoConnection() throws {
        // The list renders slightly differently on the CI runner's 1x display.
        try assertSnapshots(ConnectionsSettings(session: session([])), precision: 0.997)
    }

    func testSettingsNew() throws {
        try assertSnapshots(form(session([nil])), precision: 0.997)
    }

    func testSettingsFritzBox() throws {
        try assertSnapshots(form(session([nil], plugin: .fritzbox)), precision: 0.997)
    }

    func testSettingsDemoDevice() throws {
        try assertSnapshots(form(session([nil], plugin: .demo)), precision: 0.997)
    }

    func testSettingsConnected() async throws {
        let session = session([Credentials(values: ["address": "console.test", "apiKey": "key"])])
        session.connections[0].settings.downloadMegabits = 250
        session.connections[0].settings.uploadMegabits = 40
        _ = await session.connections[0].monitor?.poll()
        try assertSnapshots(form(session), precision: 0.997)
        session.stop()
    }

    func testSettingsCertificate() async throws {
        let session = session(
            [Credentials(values: ["address": "console.test", "apiKey": "key"])],
            error: .untrustedCertificate(fingerprint: Array(repeating: "A1", count: 32).joined(separator: ":")))
        _ = await session.connections[0].monitor?.poll()
        try assertSnapshots(form(session), precision: 0.997)
        session.stop()
    }

    func testSettingsFritzBoxUnreachable() async throws {
        // The helper always makes a UniFi plugin, which needs a key. The form shows only the fields of a FRITZ!Box.
        let credentials = Credentials(values: ["address": "fritz.box", "apiKey": "key"])
        let session = session([credentials], plugin: .fritzbox, error: .unreachable)
        _ = await session.connections[0].monitor?.poll()
        try assertSnapshots(form(session), precision: 0.997)
        session.stop()
    }

    /// The whole sheet with its buttons, in the tallest common case: a hint and the manual bandwidth.
    func testConnectionSheetSignInFailed() async throws {
        let session = session([Credentials(values: ["address": "console.test", "apiKey": "key"])], error: .unauthorized)
        session.connections[0].settings.downloadMegabits = 250
        session.connections[0].settings.uploadMegabits = 40
        _ = await session.connections[0].monitor?.poll()
        try assertSnapshots(
            ConnectionSheet(connection: session.connections[0], editsScale: false, isNew: false, remove: {}),
            precision: 0.997)
        session.stop()
    }

    /// The form scrolls, and the buttons stay visible.
    func testConnectionSheetOnSmallScreen() async throws {
        let session = session([Credentials(values: ["address": "console.test", "apiKey": "key"])])
        _ = await session.connections[0].monitor?.poll()
        let sheet = ConnectionSheet(
            connection: session.connections[0], editsScale: false, isNew: false, room: 320, remove: {})
        XCTAssertEqual(NSHostingView(rootView: sheet).fittingSize.height, 320)
        try assertSnapshots(sheet, precision: 0.997)
        session.stop()
    }

    func testSettingsKeychainFailed() throws {
        try assertSnapshots(form(session([nil], storeFails: true)), precision: 0.997)
    }

    /// Forms have a switch, whose knob is one pixel off on the CI runner. Pass `precision: 0.997`.
    private func form(_ session: AppSession) -> some View {
        ConnectionForm(connection: session.connections[0])
            .frame(width: 460)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func session(
        _ credentials: [Credentials?], plugin: PluginKind = .unifi, error: PluginError? = nil, storeFails: Bool = false
    ) -> AppSession {
        let settings = AppSettings(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        settings.connections = credentials.indices.map {
            ConnectionSettings(id: "\($0)", plugin: plugin, name: plugin.name)
        }
        let session = AppSession(
            settings: settings,
            makeStore: { id in
                FixedStore(credentials: Int(id).flatMap { credentials[$0] }, fails: storeFails)
            }
        ) { _, credentials in
            UniFiPlugin(signIn: credentials.values) { request in
                if let error { throw error }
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
        session.start()
        return session
    }

    private struct FixedStore: CredentialStore {
        let credentials: Credentials?
        let fails: Bool

        func load() throws -> Credentials? {
            if fails { throw KeychainStore.Failure(status: errSecInteractionNotAllowed) }
            return credentials
        }
        func save(_ credentials: Credentials) {}
        func delete() {}
    }

    private let scale = Bandwidth(download: 100_000_000, upload: 40_000_000)!

    /// Peaks, a full line, and a gap.
    private var window: SampleWindow {
        (0...25).reduce(into: SampleWindow()) { window, second in
            guard !(12...17).contains(second) else { return }
            window.append(Sample(
                date: Date(timeIntervalSinceReferenceDate: Double(second)),
                download: second == 8 ? 120_000_000 : 30_000_000 * (1 + sin(Double(second))),
                upload: 10_000_000 * (1 + cos(Double(second)))))
        }
    }

    private func popover(
        window: SampleWindow? = nil, state: Connection.State?, isStale: Bool = false, scale: Bandwidth? = Bandwidth(
            download: 100_000_000, upload: 40_000_000)
    ) -> some View {
        PopoverContent(
            charts: [chart(window: window, state: state, isStale: isStale, scale: scale, isDemo: true)], openSettings: {})
    }

    private func chart(
        id: String = "a", name: String = "UniFi", window: SampleWindow? = nil, state: Connection.State?,
        isStale: Bool = false, scale: Bandwidth? = Bandwidth(download: 100_000_000, upload: 40_000_000),
        isDemo: Bool = false
    ) -> PopoverChart {
        let window = window ?? self.window
        return PopoverChart(
            id: id, name: name, window: window,
            current: state == .connected && !isStale ? window.samples.last : nil, state: state, isStale: isStale,
            scale: scale, end: end, isDemo: isDemo)
    }

    private func assertSnapshots(_ content: some View, precision: Float = 0.999, testName: String = #function) throws {
        for language in ["de", "en"] {
            for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                let view = NSHostingView(rootView: content
                    .background(Color(nsColor: .windowBackgroundColor))
                    .environment(\.locale, Locale(identifier: language))
                    // Not the settings of whoever runs the tests.
                    .defaultAppStorage(UserDefaults(suiteName: UUID().uuidString)!))
                view.appearance = NSAppearance(named: appearance)
                view.frame.size = view.fittingSize

                printImage(try render(view), name: "\(testName.filter { $0 != "(" && $0 != ")" }).\(language)-\(name).png")
                // System controls such as switches render slightly differently on the CI runner's 1x display.
                assertSnapshot(
                    of: try render(view), as: .image(precision: precision), named: "\(language)-\(name)",
                    testName: testName)
            }
        }
    }

    private func printImage(_ image: NSImage, name: String) {
        guard ["testPopover", "testNotSetUp", "testSettingsGeneral", "testSettingsNoConnection", "testConnectionSheet"]
            .contains(where: name.hasPrefix), !name.contains("Several"),
            let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        rep.size = image.size
        let text = rep.representation(using: .png, properties: [:])!.base64EncodedString()
        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(index, offsetBy: 3000, limitedBy: text.endIndex) ?? text.endIndex
            print("SNAPSHOT|\(name)|\(text[index..<next])")
            index = next
        }
    }

    /// Renders at a fixed 2x scale in sRGB, so images don't depend on the display of the machine.
    private func render(_ view: NSView) throws -> NSImage {
        let size = view.bounds.size
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)?
            .retagging(with: .sRGB))
        bitmap.size = size
        view.layoutSubtreeIfNeeded()
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let image = NSImage(size: size)
        image.addRepresentation(bitmap)
        return image
    }
}
