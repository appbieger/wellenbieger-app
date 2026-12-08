import SwiftUI
import Testing
@testable import WellenBieger

@MainActor
struct TrafficGraphTests {
    @Test func dashesTheLinesOnlyWhenGrayAndNotLive() {
        #expect(!graph(isLive: false, style: .gray).strokeStyle.dash.isEmpty)
        #expect(graph(isLive: true, style: .gray).strokeStyle.dash.isEmpty)
        #expect(graph(isLive: false, style: .faded).strokeStyle.dash.isEmpty)
        #expect(graph(isLive: true, style: .faded).strokeStyle.dash.isEmpty)
    }

    @Test func keepsTheLineWidthWhenDashed() {
        let dashed = graph(isLive: false, style: .gray).strokeStyle
        #expect(dashed.lineWidth == graph(isLive: true, style: .gray).strokeStyle.lineWidth)
    }

    private func graph(isLive: Bool, style: TrafficGraph.InactiveStyle) -> TrafficGraph {
        TrafficGraph(
            segments: [], scale: Bandwidth(download: 100, upload: 40)!, end: .now, isLive: isLive, inactiveStyle: style)
    }
}
