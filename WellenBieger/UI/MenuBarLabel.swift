import SwiftUI

enum MenuBarStyle: String, CaseIterable {
    case graph
    case numbers

    static let key = "menuBarStyle"

    static var current: MenuBarStyle {
        UserDefaults.standard.string(forKey: key).flatMap(MenuBarStyle.init) ?? .graph
    }

    var title: String {
        switch self {
        case .graph: String(localized: "menu.style.graph")
        case .numbers: String(localized: "menu.style.numbers")
        }
    }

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
                Image(systemName: "waveform.path.ecg")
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
                Text(charts.map(numbers).joined(separator: "  "))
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
                id: chart.id, name: charts.count > 1 ? shortName(chart) : nil, segments: monitor.window.segments,
                scale: monitor.scale, end: monitor.window.samples.last?.date ?? .now, isLive: monitor.isLive)
        }))
        renderer.scale = 2
        return renderer.nsImage
    }

    /// Several connections in a row of text would disappear behind the notch, so download is above upload.
    private var numbersImage: NSImage? {
        let renderer = ImageRenderer(content: MenuBarNumbers(items: charts.map { chart in
            let current = chart.monitor.current
            return MenuBarNumbers.Item(
                id: chart.id, name: shortName(chart), download: text(current?.download), upload: text(current?.upload))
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

    private func shortName(_ chart: AppSession.Chart) -> String {
        String(chart.name.prefix(3))
    }

    private func numbers(_ chart: AppSession.Chart) -> String {
        let current = chart.monitor.current
        return String(localized: "menuBar.numbers \(text(current?.download)) \(text(current?.upload))")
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
        /// Tells several connections apart.
        let name: String?
        let segments: [[Sample]]
        let scale: Bandwidth?
        let end: Date
        let isLive: Bool
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(items) { item in
                HStack(spacing: 5) {
                    if let name = item.name {
                        // ponytail: gray reads on a light and a dark menu bar. An image can't follow its color.
                        Text(verbatim: name).font(.system(size: 8, weight: .semibold)).foregroundStyle(.gray)
                    }
                    if let scale = item.scale {
                        MiniGraph(segments: item.segments, scale: scale, end: item.end, isLive: item.isLive)
                            // A wide item disappears behind the notch of a full menu bar.
                            .frame(width: items.count > 1 ? 28 : 40)
                    } else {
                        Text("traffic.none").font(.system(size: 11)).foregroundStyle(.gray)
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
        let name: String
        let download: String
        let upload: String
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 10) {
            ForEach(items) { item in
                HStack(spacing: 5) {
                    Text(verbatim: item.name).font(.system(size: 8, weight: .semibold))
                    VStack(alignment: .leading, spacing: 0) {
                        Text(verbatim: "↓ \(item.download)")
                        Text(verbatim: "↑ \(item.upload)")
                    }
                    .font(.system(size: 9, weight: .medium))
                    .monospacedDigit()
                }
            }
        }
        .fixedSize()
        .frame(height: 22)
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
