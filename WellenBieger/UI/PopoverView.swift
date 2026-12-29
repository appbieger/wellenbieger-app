import SwiftUI

struct PopoverView: View {
    /// The graph moves about 15 points per second, so more frames only cost power.
    private static let frame: TimeInterval = 1.0 / 15

    let session: AppSession
    let menu: AppMenu

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var isVisible = true

    var body: some View {
        content.background(WindowVisibility { isVisible = $0 })
    }

    @ViewBuilder
    private var content: some View {
        let charts = session.charts
        if charts.isEmpty, session.isMissingCredentials {
            KeychainFailedView(retry: session.start)
        } else if charts.isEmpty {
            NotSetUpView(
                connect: connect,
                startDemo: { _ = session.add(.demo) })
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
                    openSettings: showSettings,
                    edit: { request in
                        session.connectionToEdit = request
                        showSettings()
                    },
                    connect: connect,
                    giveFeedback: menu.giveFeedback,
                    quit: menu.quit)
            }
        }
    }

    /// Opens a new connection in the settings.
    private func connect(_ plugin: PluginKind) {
        session.pluginToAdd = plugin
        showSettings()
    }

    /// The popover would stay in front of the settings until the next click.
    private func showSettings() {
        dismiss()
        menu.showSettings()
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
    let openSettings: () -> Void
    /// Opens a connection in the settings.
    var edit: (AppSession.EditRequest) -> Void = { _ in }
    /// Opens a new connection in the settings.
    var connect: (PluginKind) -> Void = { _ in }
    var giveFeedback: () -> Void = {}
    var quit: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if charts.count > Self.maximumCharts {
                ScrollView { list }
                    .frame(height: min(600, (NSScreen.main?.visibleFrame.height ?? 800) * 0.7))
            } else {
                list
            }
            HStack {
                if charts.count == 1, charts[0].isDemo {
                    DemoBadge()
                    // The way from the demo to the real thing.
                    Menu("demo.connect") {
                        ForEach(PluginKind.routers) { plugin in
                            Button("settings.add.plugin \(plugin.name)") { connect(plugin) }
                        }
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .accessibilityIdentifier("popover.connect")
                }
                Spacer()
                more
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding()
        .frame(width: 320)
    }

    /// A click opens the settings. A right-click shows the menu of the menu bar item, so Quit is close at hand.
    /// A `Menu` with a primary action opened its menu on a plain click instead.
    private var more: some View {
        Button(action: openSettings) {
            Label("menu.settings", systemImage: "gearshape")
                .labelStyle(.iconOnly)
                .font(.body)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("menu.settings")
        .accessibilityIdentifier("popover.settings")
        .contextMenu {
            Button("menu.settings", action: openSettings)
            Button("menu.feedback", action: giveFeedback)
            Divider()
            Button("menu.quit", action: quit)
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(charts) { chart in
                ChartView(chart: chart, showsName: charts.count > 1) { edit($0 ? .init(id: chart.id, editsScale: true) : .init(id: chart.id)) }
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

/// One connection: its rates above its graph. Alone, it fills the popover with large rates. One of several, it's a
/// group like in Control Center, with its name and small rates in its header. Both show the limits at the graph's edge.
private struct ChartView: View {
    let chart: PopoverChart
    /// With a single connection, the name says nothing new.
    let showsName: Bool
    /// Opens the connection in the settings, with the manual bandwidth if `true`.
    let edit: (_ scale: Bool) -> Void

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var window: SampleWindow { chart.window }
    private var current: Sample? { chart.current }
    private var state: Connection.State? { chart.state }
    private var scale: Bandwidth? { chart.scale }

    var body: some View {
        VStack(alignment: .leading, spacing: showsName ? 6 : 10) {
            if showsName { cardHeader } else { largeRates }
            graph.frame(height: showsName ? 80 : 140)
        }
        .padding(showsName ? 10 : 0)
        .background(showsName ? AnyShapeStyle(.fill.quaternary) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .contain)
    }

    private var largeRates: some View {
        HStack(alignment: .top) {
            rate("traffic.download", symbol: "arrow.down", color: Color(.download), current?.download)
            Spacer()
            rate("traffic.upload", symbol: "arrow.up", color: Color(.upload), current?.upload)
        }
    }

    private var cardHeader: some View {
        HStack(spacing: 6) {
            Text(verbatim: chart.name).font(.headline).lineLimit(1)
            // A demo named "Demo" needs no second label.
            if chart.isDemo, chart.name != PluginKind.demo.name {
                DemoBadge()
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            compactRate("traffic.download", symbol: "arrow.down", color: Color(.download), current?.download)
            compactRate("traffic.upload", symbol: "arrow.up", color: Color(.upload), current?.upload)
            Text("traffic.unit")
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    private func compactRate(_ title: LocalizedStringKey, symbol: String, color: Color, _ value: Double?) -> some View {
        Label {
            Text(value.map { RateText.megabits($0, locale: locale) } ?? String(localized: "traffic.none"))
        } icon: {
            Image(systemName: symbol)
        }
        .labelStyle(CompactLabelStyle())
        .font(.callout.weight(.semibold))
        .monospacedDigit()
        .foregroundStyle(value == nil ? .gray : color)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(value.map { "traffic.megabits \(RateText.megabits($0, locale: locale))" } ?? "traffic.none"))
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
            .font(.title2.weight(.semibold))
            .monospacedDigit()
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : .default, value: value)
            .foregroundStyle(value == nil ? .secondary : .primary)
        }
        .frame(width: 136, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var graph: some View {
        ZStack {
            if let scale {
                TrafficGraph(segments: window.segments, scale: scale, end: chart.end, isLive: isLive)
                    // Steps back further behind a notice, so the notice stays readable.
                    .opacity(notice == nil ? 1 : 0.4)
                    .overlay(alignment: .topLeading) { axis(scale.download) }
                    .overlay(alignment: .bottomLeading) { axis(scale.upload) }
                    .help("graph.title")
                    .accessibilityHidden(true)
            } else if state == .connected {
                VStack(spacing: 6) {
                    Text("graph.noScale").foregroundStyle(.secondary)
                    Button("graph.editScale") { edit(true) }
                        .controlSize(showsName ? .small : .regular)
                        .accessibilityIdentifier("popover.editScale")
                }
                .multilineTextAlignment(.center)
            }
            if let notice { noticeView(notice) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private enum Notice {
        case connecting, stale, unreachable, unauthorized

        var text: LocalizedStringKey {
            switch self {
            case .connecting: "state.connecting"
            case .stale: "state.stale"
            case .unreachable: "state.unreachable"
            case .unauthorized: "state.unauthorized"
            }
        }

        var symbol: String? {
            switch self {
            case .connecting: nil
            case .stale: "clock.badge.exclamationmark"
            case .unreachable: "wifi.slash"
            case .unauthorized: "key.slash"
            }
        }

        /// The user can do something about it in the settings.
        var needsAction: Bool { self == .unreachable || self == .unauthorized }
    }

    private var notice: Notice? {
        if chart.isStale { return .stale }
        return switch state {
        case .connected: nil
        case nil: .connecting
        case .unreachable: .unreachable
        case .unauthorized: .unauthorized
        }
    }

    private func noticeView(_ notice: Notice) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                if let symbol = notice.symbol {
                    Image(systemName: symbol).foregroundStyle(.secondary)
                } else {
                    ProgressView().controlSize(.small)
                }
                Text(notice.text)
            }
            .font(.callout.weight(.medium))
            if notice.needsAction {
                Button("popover.check") { edit(false) }
                    .controlSize(.small)
                    .accessibilityIdentifier("popover.check")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.thickMaterial, in: RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
    }

    private var isLive: Bool { state == .connected && !chart.isStale }

    private func axis(_ rate: Double) -> some View {
        Text(verbatim: RateText.maximum(rate, locale: locale))
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
    }
}

/// An arrow and a number, close together.
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 2) {
            configuration.icon.imageScale(.small)
            configuration.title
        }
    }
}

/// Shown instead of `NotSetUpView`, which would look as if the connections were gone.
private struct KeychainFailedView: View {
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "key.slash")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("state.keychainFailed").font(.headline)
            Text("popover.keychainFailed.help")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button("settings.retry", action: retry)
                .buttonStyle(.borderedProminent)
        }
        .padding()
        .frame(width: 320)
    }
}

/// What the popover shows before the app is set up, built like `ContentUnavailableView`.
struct NotSetUpView: View {
    let connect: (PluginKind) -> Void
    let startDemo: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "waveform")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("notSetUp.title").font(.headline)
            Text("notSetUp.help")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                ForEach(PluginKind.routers) { plugin in
                    Button("settings.add.plugin \(plugin.name)") { connect(plugin) }
                        .buttonStyle(.borderedProminent)
                }
            }
            Button("notSetUp.demo", action: startDemo)
                .buttonStyle(.link)
        }
        .padding()
        .frame(width: 320)
    }
}
