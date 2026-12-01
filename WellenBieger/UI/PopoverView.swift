import SwiftUI

struct PopoverView: View {
    /// The graph moves about 15 points per second, so more frames only cost power.
    private static let frame: TimeInterval = 1.0 / 15

    let session: AppSession
    let menu: AppMenu

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = true

    var body: some View {
        content.background(WindowVisibility { isVisible = $0 })
    }

    @ViewBuilder
    private var content: some View {
        let charts = session.charts
        if charts.isEmpty {
            NotSetUpView(openSettings: menu.showSettings, startDemo: { _ = session.add(.demo) })
        } else {
            TimelineView(.animation(minimumInterval: reduceMotion ? 1 : Self.frame, paused: !isVisible)) { context in
                PopoverContent(
                    charts: charts.map { chart in
                        let monitor = chart.monitor
                        return PopoverChart(
                            id: chart.id, name: chart.name, window: monitor.window, current: monitor.current,
                            state: monitor.connection.state, isStale: monitor.isStale, scale: monitor.scale,
                            end: end(at: context.date, delay: monitor.graphDelay), isDemo: chart.isDemo)
                    },
                    showMenu: menu.showAtMouse)
            }
        }
    }

    private func end(at date: Date, delay: TimeInterval) -> Date {
        #if DEBUG
        if let end = ScreenshotMode.end { return end }
        #endif
        return date - delay
    }
}

/// One connection at one moment.
struct PopoverChart: Identifiable {
    let id: String
    let name: String
    let window: SampleWindow
    let current: Sample?
    let state: Connection.State?
    var isStale = false
    let scale: Bandwidth?
    let end: Date
    var isDemo = false
}

/// The popover at one moment.
struct PopoverContent: View {
    /// More connections than this don't fit on a small screen, so they scroll.
    private static let maximumCharts = 3

    let charts: [PopoverChart]
    let showMenu: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if charts.count > Self.maximumCharts {
                ScrollView { list }.frame(height: 600)
            } else {
                list
            }
            HStack {
                Text("graph.title")
                // Several graphs carry their own badges.
                if charts.count == 1, charts[0].isDemo { DemoBadge() }
                Spacer()
                Button(action: showMenu) {
                    Label("menu.more", systemImage: "ellipsis.circle")
                        .labelStyle(.iconOnly)
                        .font(.body)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("menu.more")
                .accessibilityIdentifier("popover.more")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding()
        .frame(width: 320)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(charts) { chart in
                ChartView(chart: chart, showsName: charts.count > 1)
            }
        }
    }
}

private struct DemoBadge: View {
    var body: some View {
        Text("demo.badge")
            .padding(.horizontal, 6)
            .background(.quaternary, in: Capsule())
    }
}

private struct ChartView: View {
    let chart: PopoverChart
    /// With a single connection, the name says nothing new.
    let showsName: Bool

    @Environment(\.locale) private var locale

    private var window: SampleWindow { chart.window }
    private var current: Sample? { chart.current }
    private var state: Connection.State? { chart.state }
    private var isStale: Bool { chart.isStale }
    private var scale: Bandwidth? { chart.scale }
    private var end: Date { chart.end }

    var body: some View {
        VStack(alignment: .leading, spacing: showsName ? 6 : 12) {
            if showsName {
                HStack {
                    Text(verbatim: chart.name).font(.headline).lineLimit(1)
                    if chart.isDemo {
                        DemoBadge()
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            HStack(alignment: .top) {
                rate("traffic.download", symbol: "arrow.down", color: Color(.download), current?.download)
                Spacer()
                rate("traffic.upload", symbol: "arrow.up", color: Color(.upload), current?.upload)
            }
            graph
                .frame(height: showsName ? 110 : 160)
        }
        .accessibilityElement(children: .contain)
    }

    private func rate(_ title: LocalizedStringKey, symbol: String, color: Color, _ value: Double?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                Text(title).foregroundStyle(.secondary)
            } icon: {
                Image(systemName: symbol).foregroundStyle(value == nil ? .gray : color)
            }
            .font(.subheadline)
            Group {
                if let value {
                    Text("traffic.megabits \(RateText.megabits(value, locale: locale))")
                } else {
                    Text("traffic.none")
                }
            }
            .font(.title2)
            .monospacedDigit()
            .foregroundStyle(value == nil ? .secondary : .primary)
        }
        .frame(width: 136, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var graph: some View {
        ZStack {
            if let scale {
                VStack(alignment: .leading, spacing: 4) {
                    maximum(scale.download, symbol: "arrow.down", color: Color(.download))
                    TrafficGraph(segments: window.segments, scale: scale, end: end, isLive: isLive)
                        .accessibilityHidden(true)
                    maximum(scale.upload, symbol: "arrow.up", color: Color(.upload))
                }
            } else if state == .connected {
                Text("graph.noScale").foregroundStyle(.secondary)
            }
            if let message = isStale ? Self.staleMessage : state.message {
                Label(message.text, systemImage: message.symbol)
                    .padding(8)
                    .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private static let staleMessage: (text: LocalizedStringKey, symbol: String) = ("state.stale", "pause.circle")

    private var isLive: Bool { state == .connected && !isStale }

    /// The arrow tells which direction the limit belongs to, also when both are the same.
    private func maximum(_ rate: Double, symbol: String, color: Color) -> some View {
        Label {
            Text("graph.maximum \(RateText.maximum(rate, locale: locale))")
        } icon: {
            Image(systemName: symbol).foregroundStyle(isLive ? color : .gray)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

extension Optional<Connection.State> {
    /// What the app says about a connection, or `nil` if it works.
    var message: (text: LocalizedStringKey, symbol: String)? {
        switch self {
        case .connected: nil
        case .unreachable: ("state.unreachable", "wifi.slash")
        case .unauthorized: ("state.unauthorized", "key.slash")
        case nil: ("state.connecting", "ellipsis")
        }
    }
}

/// What the popover shows before the app is set up.
struct NotSetUpView: View {
    let openSettings: () -> Void
    let startDemo: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text("notSetUp.title").font(.headline)
            Text("notSetUp.help")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("menu.settings", action: openSettings)
                .buttonStyle(.borderedProminent)
            Button("notSetUp.demo", action: startDemo)
        }
        .padding()
        .frame(width: 320)
    }
}
