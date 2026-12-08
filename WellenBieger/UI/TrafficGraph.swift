import SwiftUI

/// Download above and upload below the baseline, each scaled to what the line can carry in that direction.
///
/// Drawn by hand, because Charts takes too much CPU time for a graph that moves.
struct TrafficGraph: View {
    let segments: [[Sample]]
    let scale: Bandwidth
    let end: Date
    let isLive: Bool
    var inactiveStyle = InactiveStyle.faded

    /// How the graph shows values that aren't live.
    enum InactiveStyle {
        /// Keeps the colors, so that download and upload stay apart, but steps back.
        case faded
        /// Tells at a glance that nothing is live, where the graph is too small to tell faded colors apart. The lines
        /// are also dashed, so that the state doesn't depend on the color alone.
        case gray
    }

    private static let lineWidth = 1.5
    private static let fadedOpacity = 0.4
    /// Short enough that a dash still shows on a small graph in the menu bar.
    private static let dash: [CGFloat] = [3, 2]

    /// The style of the download and upload lines.
    var strokeStyle: StrokeStyle {
        StrokeStyle(
            lineWidth: Self.lineWidth, lineJoin: .round, dash: !isLive && inactiveStyle == .gray ? Self.dash : [])
    }

    var body: some View {
        Canvas { context, size in
            let middle = size.height / 2
            // The line stays inside at the maximum.
            let height = middle - Self.lineWidth / 2
            for segment in segments {
                draw(segment, color: color(.download), in: context, size: size) {
                    middle - share($0.download, of: scale.download) * height
                }
                draw(segment, color: color(.upload), in: context, size: size) {
                    middle + share($0.upload, of: scale.upload) * height
                }
            }
            context.stroke(
                Path { $0.move(to: CGPoint(x: 0, y: middle)); $0.addLine(to: CGPoint(x: size.width, y: middle)) },
                with: .color(.gray), lineWidth: 0.5)
        }
        // The oldest sample lies before the window, and a Canvas draws beyond its frame.
        .clipped()
    }

    private func draw(
        _ segment: [Sample], color: Color, in context: GraphicsContext, size: CGSize, y: (Sample) -> Double
    ) {
        let points = segment.map { sample in
            CGPoint(
                x: (1 + sample.date.timeIntervalSince(end) / SampleWindow.duration) * size.width, y: y(sample))
        }
        guard let first = points.first, let last = points.last, points.count > 1 else { return }
        let line = Path.monotone(through: points)
        var area = line
        area.addLine(to: CGPoint(x: last.x, y: size.height / 2))
        area.addLine(to: CGPoint(x: first.x, y: size.height / 2))
        area.closeSubpath()
        context.fill(area, with: .color(color.opacity(0.2)))
        context.stroke(line, with: .color(color), style: strokeStyle)
    }

    private func color(_ resource: ColorResource) -> Color {
        if isLive { return Color(resource) }
        return switch inactiveStyle {
        case .faded: Color(resource).opacity(Self.fadedOpacity)
        case .gray: .gray
        }
    }

    private func share(_ rate: Double, of maximum: Double) -> Double {
        min(rate / maximum, 1)
    }
}

extension Path {
    /// A smooth curve through points with rising `x`. It's monotone between two points, so it neither cuts off nor adds
    /// peaks (Steffen's method).
    static func monotone(through points: [CGPoint]) -> Path {
        Path { path in
            guard let first = points.first else { return }
            path.move(to: first)
            guard points.count > 1 else { return }
            let slopes = zip(points, points.dropFirst()).map { ($1.y - $0.y) / ($1.x - $0.x) }
            let widths = zip(points, points.dropFirst()).map { $1.x - $0.x }
            var tangents = [CGFloat](repeating: 0, count: points.count)
            for index in 1..<max(points.count - 1, 1) {
                let before = slopes[index - 1]
                let after = slopes[index]
                guard before * after > 0 else { continue }
                let mean = (before * widths[index] + after * widths[index - 1]) / (widths[index - 1] + widths[index])
                let size = min(abs(before), abs(after), abs(mean) / 2) * 2
                tangents[index] = before < 0 ? -size : size
            }
            let end = points.count - 1
            tangents[0] = points.count == 2 ? slopes[0] : (3 * slopes[0] - tangents[1]) / 2
            tangents[end] = points.count == 2 ? slopes[0] : (3 * slopes[end - 1] - tangents[end - 1]) / 2
            for index in 1..<points.count {
                let from = points[index - 1]
                let to = points[index]
                let third = (to.x - from.x) / 3
                path.addCurve(
                    to: to,
                    control1: CGPoint(x: from.x + third, y: from.y + tangents[index - 1] * third),
                    control2: CGPoint(x: to.x - third, y: to.y - tangents[index] * third))
            }
        }
    }
}
