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
            MiniGraph(segments: window.segments, scale: scale, end: end, isLive: true)
            MiniGraph(segments: window.segments, scale: scale, end: end, isLive: false)
        }.padding(4))
    }

    func testNotSetUp() throws {
        try assertSnapshots(NotSetUpView(openSettings: {}, startDemo: {}))
    }

    func testSettingsDemo() throws {
        let session = session(credentials: nil)
        session.settings.isDemo = true
        // The knob of the switch is one pixel off on the CI runner, which weighs more in a small image.
        try assertSnapshots(SettingsView(session: session), precision: 0.997)
    }

    func testSettingsNew() throws {
        try assertSnapshots(SettingsView(session: session(credentials: nil)))
    }

    func testSettingsFritzBox() throws {
        let session = session(credentials: nil)
        session.settings.plugin = .fritzbox
        try assertSnapshots(SettingsView(session: session))
    }

    func testSettingsConnected() async throws {
        let session = session(credentials: Credentials(values: ["address": "console.test", "apiKey": "key"]))
        session.settings.downloadMegabits = 250
        session.settings.uploadMegabits = 40
        session.start()
        _ = await session.monitor?.poll()
        try assertSnapshots(SettingsView(session: session))
        session.stop()
    }

    func testSettingsCertificate() async throws {
        let session = session(
            credentials: Credentials(values: ["address": "console.test", "apiKey": "key"]),
            error: .untrustedCertificate(fingerprint: Array(repeating: "A1", count: 32).joined(separator: ":")))
        session.start()
        _ = await session.monitor?.poll()
        try assertSnapshots(SettingsView(session: session))
        session.stop()
    }

    func testSettingsKeychainFailed() throws {
        let session = session(credentials: nil, storeFails: true)
        session.start()
        try assertSnapshots(SettingsView(session: session))
    }

    private func session(credentials: Credentials?, error: PluginError? = nil, storeFails: Bool = false) -> AppSession {
        AppSession(
            settings: AppSettings(defaults: UserDefaults(suiteName: UUID().uuidString)!),
            makeStore: { _ in FixedStore(credentials: credentials, fails: storeFails) }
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
        let window = window ?? self.window
        return PopoverContent(
            window: window, current: state == .connected && !isStale ? window.samples.last : nil, state: state,
            isStale: isStale, scale: scale,
            isDemo: true, end: end, showMenu: {})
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

                // System controls such as switches render slightly differently on the CI runner's 1x display.
                assertSnapshot(
                    of: try render(view), as: .image(precision: precision), named: "\(language)-\(name)",
                    testName: testName)
            }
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
