import Charts
import SwiftUI

/// Download above and upload below the baseline, each scaled to what the line can carry in that direction.
struct TrafficGraph: View {
    let segments: [[Sample]]
    let scale: Bandwidth
    let end: Date
    let isLive: Bool

    var body: some View {
        Chart {
            ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                ForEach(segment, id: \.date) { sample in
                    marks(sample.date, share(sample.download, of: scale.download), "download \(index)",
                        isLive ? Color(.download) : .gray)
                    marks(sample.date, -share(sample.upload, of: scale.upload), "upload \(index)",
                        isLive ? Color(.upload) : .gray)
                }
            }
            RuleMark(y: .value("graph.title", 0))
                .lineStyle(StrokeStyle(lineWidth: 0.5))
                .foregroundStyle(.gray)
        }
        .chartXScale(domain: end.addingTimeInterval(-SampleWindow.duration)...end)
        .chartYScale(domain: -1...1)
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartPlotStyle { $0.clipped() }
    }

    /// Monotone curves smooth the line without cutting off or adding peaks.
    @ChartContentBuilder
    private func marks(_ date: Date, _ value: Double, _ series: String, _ color: Color) -> some ChartContent {
        AreaMark(
            x: .value("graph.time", date), yStart: .value("graph.title", 0), yEnd: .value("graph.title", value),
            series: .value("graph.title", series))
            .interpolationMethod(.monotone)
            .foregroundStyle(color.opacity(0.2))
        LineMark(
            x: .value("graph.time", date), y: .value("graph.title", value), series: .value("graph.title", series))
            .interpolationMethod(.monotone)
            .lineStyle(StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            .foregroundStyle(color)
    }

    private func share(_ rate: Double, of maximum: Double) -> Double {
        min(rate / maximum, 1)
    }
}
