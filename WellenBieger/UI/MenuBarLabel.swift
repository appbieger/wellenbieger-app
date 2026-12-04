import SwiftUI

enum MenuBarStyle: String, CaseIterable {
    case graph
    case numbers

    static let key = "menuBarStyle"

    var titleKey: LocalizedStringKey {
        switch self {
        case .graph: "menu.style.graph"
        case .numbers: "menu.style.numbers"
        }
    }
}

struct MenuBarLabel: View {
    let session: AppSession
    let menu: AppMenu
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Group {
            let charts = session.charts.filter(\.isInMenuBar)
            if charts.isEmpty {
                Image(systemName: "waveform")
                    .accessibilityLabel(
                        Text(session.charts.isEmpty ? "menuBar.accessibility.notSetUp" : "menuBar.title"))
            } else {
                TrafficLabel(charts: charts)
            }
        }
        // The label is the one view that always exists, so it passes the action on to the AppKit menu.
        .onAppear { menu.openSettings = { openSettings() } }
    }
}

private struct TrafficLabel: View {
    let charts: [AppSession.Chart]
    @AppStorage(MenuBarStyle.key) private var style = MenuBarStyle.graph

    var body: some View {
        Group {
            if style == .graph, let image {
                Image(nsImage: image)
            } else if charts.count > 1, let numbersImage {
                Image(nsImage: numbersImage)
            } else {
                Text(charts.map(numbers).joined(separator: "  ")).monospacedDigit()
            }
        }
        .accessibilityLabel(charts.map(accessibilityLabel).joined(separator: ". "))
    }

    /// The menu bar shows only text and images, so the graphs are drawn as one image. `nil` if there's no graph yet.
    private var image: NSImage? {
        guard charts.contains(where: { $0.monitor.scale != nil }) else { return nil }
        let renderer = ImageRenderer(content: MenuBarGraphs(items: charts.map { chart in
            let monitor = chart.monitor
            return MenuBarGraphs.Item(
                id: chart.id, label: chart.label, segments: monitor.window.segments,
                scale: monitor.scale, end: monitor.window.samples.last?.date ?? .now, isLive: monitor.isLive,
                download: text(monitor.current?.download), upload: text(monitor.current?.upload))
        }))
        renderer.scale = 2
        return renderer.nsImage
    }

    /// Several connections in a row of text would disappear behind the notch, so download is above upload.
    private var numbersImage: NSImage? {
        let renderer = ImageRenderer(content: MenuBarNumbers(items: charts.map { chart in
            let current = chart.monitor.current
            return MenuBarNumbers.Item(
                id: chart.id, label: chart.label, symbol: chart.plugin.symbol, number: number(of: chart),
                download: text(current?.download), upload: text(current?.upload))
        }))
        renderer.scale = 2
        let image = renderer.nsImage
        // Takes the color of the menu bar.
        image?.isTemplate = true
        return image
    }

    private func text(_ rate: Double?) -> String {
        rate.map { RateText.megabits($0) } ?? String(localized: "traffic.none")
    }

    /// Tells two devices of the same kind apart, which share a symbol. A label replaces the symbol, so it needs none.
    private func number(of chart: AppSession.Chart) -> Int? {
        let same = charts.filter { $0.plugin == chart.plugin && $0.label == nil }
        guard same.count > 1 else { return nil }
        return (same.firstIndex { $0.id == chart.id } ?? 0) + 1
    }

    private func numbers(_ chart: AppSession.Chart) -> String {
        let current = chart.monitor.current
        return String(localized: "menuBar.numbers \(padded(text(current?.download))) \(padded(text(current?.upload)))")
    }

    /// Figure spaces keep the item as wide as a rate with five characters, so the items left of it don't move.
    private func padded(_ rate: String) -> String {
        String(repeating: "\u{2007}", count: max(0, 5 - rate.count)) + rate
    }

    private func accessibilityLabel(_ chart: AppSession.Chart) -> String {
        let label = if let current = chart.monitor.current {
            String(localized: """
                menuBar.accessibility \(RateText.megabits(current.download)) \(RateText.megabits(current.upload))
                """)
        } else if chart.monitor.isStale {
            String(localized: "menuBar.accessibility.stale")
        } else {
            String(localized: "menuBar.accessibility.noConnection")
        }
        return charts.count > 1 ? "\(chart.name): \(label)" : label
    }
}

/// The mini graphs of all connections, side by side.
struct MenuBarGraphs: View {
    struct Item: Identifiable {
        let id: String
        /// The user's short label for the connection.
        var label: String?
        let segments: [[Sample]]
        let scale: Bandwidth?
        let end: Date
        let isLive: Bool
        /// Shown instead of a graph without a scale.
        var download = ""
        var upload = ""
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(items) { item in
                // A thin line keeps the graphs apart. The popover names them in the same order.
                if item.id != items.first?.id {
                    // ponytail: gray reads on a light and a dark menu bar. An image can't follow its color.
                    Rectangle().fill(.gray.opacity(0.6)).frame(width: 1, height: 14)
                }
                if let label = item.label { ShortLabel(text: label).foregroundStyle(.gray) }
                Group {
                    if let scale = item.scale {
                        MiniGraph(segments: item.segments, scale: scale, end: item.end, isLive: item.isLive)
                            // A wide item disappears behind the notch of a full menu bar.
                            .frame(width: items.count > 1 ? 28 : 40)
                    } else {
                        // The rates are known even without a scale, and a dash would look like no connection.
                        RateColumn(download: item.download, upload: item.upload).foregroundStyle(.gray)
                    }
                }
            }
        }
        // The names must not give way to the graphs.
        .fixedSize()
    }
}

/// The numbers of several connections, side by side.
struct MenuBarNumbers: View {
    struct Item: Identifiable {
        let id: String
        /// The user's short label, shown instead of the symbol.
        var label: String?
        /// The symbol of the kind of device, as in the settings.
        let symbol: String
        /// Tells two devices of the same kind apart.
        var number: Int?
        let download: String
        let upload: String
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(items) { item in
                HStack(spacing: 3) {
                    if let label = item.label {
                        ShortLabel(text: label)
                    } else {
                        Image(systemName: item.symbol).font(.system(size: 10))
                        if let number = item.number { Text(verbatim: "\(number)").font(.system(size: 9, weight: .semibold)) }
                    }
                    RateColumn(download: item.download, upload: item.upload)
                }
            }
        }
        .fixedSize()
        .frame(height: 22)
    }
}

/// The user's label for a connection, small enough to leave room for the graph.
private struct ShortLabel: View {
    let text: String

    var body: some View {
        Text(verbatim: text).font(.system(size: 9, weight: .semibold)).lineLimit(1)
    }
}

/// Download above upload, each as wide as a rate with five characters, so the item keeps its width.
struct RateColumn: View {
    let download: String
    let upload: String

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            row("↓", download)
            row("↑", upload)
        }
        .font(.system(size: 9, weight: .medium))
        .monospacedDigit()
    }

    private func row(_ arrow: String, _ rate: String) -> some View {
        HStack(spacing: 2) {
            Text(verbatim: arrow)
            ZStack(alignment: .trailing) {
                Text(verbatim: "8.888").hidden()
                Text(verbatim: rate)
            }
        }
    }
}

struct MiniGraph: View {
    let segments: [[Sample]]
    let scale: Bandwidth
    let end: Date
    let isLive: Bool

    var body: some View {
        TrafficGraph(segments: segments, scale: scale, end: end, isLive: isLive, inactiveStyle: .gray)
            .frame(height: 18)
    }
}
