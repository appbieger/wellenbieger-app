import SwiftUI
import Testing
@testable import WellenBieger

struct MonotonePathTests {
    private let points = [(0, 5), (1, 9), (2, 0), (3, 0.125), (5, 8), (6, 8), (7, 3)].map { CGPoint(x: $0.0, y: $0.1) }

    @Test func goesThroughAllPoints() {
        #expect(curves(points).map(\.to) == Array(points.dropFirst()))
    }

    /// A Bézier curve stays between the lowest and highest of its four points.
    @Test func addsNoPeaks() {
        for (from, curve) in zip(points, curves(points)) {
            let range = min(from.y, curve.to.y)...max(from.y, curve.to.y)
            #expect(range.contains(curve.control1.y))
            #expect(range.contains(curve.control2.y))
        }
    }

    @Test func handlesFewPoints() {
        #expect(Path.monotone(through: []).isEmpty)
        #expect(curves([CGPoint(x: 1, y: 1)]).isEmpty)
        #expect(curves([CGPoint(x: 0, y: 0), CGPoint(x: 1, y: 1)]).count == 1)
    }

    private func curves(_ points: [CGPoint]) -> [(to: CGPoint, control1: CGPoint, control2: CGPoint)] {
        var curves: [(to: CGPoint, control1: CGPoint, control2: CGPoint)] = []
        Path.monotone(through: points).forEach {
            if case .curve(let to, let control1, let control2) = $0 { curves.append((to, control1, control2)) }
        }
        return curves
    }
}
