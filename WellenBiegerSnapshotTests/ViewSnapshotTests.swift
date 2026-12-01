import AppKit
import SnapshotTesting
import SwiftUI
import XCTest
@testable import WellenBieger

@MainActor
final class ViewSnapshotTests: XCTestCase {
    func testMenuContent() throws {
        try assertSnapshots(VStack { MenuContent() }.buttonStyle(.plain).padding())
    }

    private func assertSnapshots(_ content: some View, testName: String = #function) throws {
        for language in ["de", "en"] {
            for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                let view = NSHostingView(rootView: content
                    .background(Color(nsColor: .windowBackgroundColor))
                    .environment(\.locale, Locale(identifier: language)))
                view.appearance = NSAppearance(named: appearance)
                view.frame.size = view.fittingSize

                // System controls such as switches render slightly differently on the CI runner's 1x display.
                assertSnapshot(
                    of: try render(view), as: .image(precision: 0.999), named: "\(language)-\(name)",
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
