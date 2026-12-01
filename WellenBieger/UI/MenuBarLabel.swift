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
            if let monitor = session.monitor {
                TrafficLabel(monitor: monitor)
            } else {
                Image(systemName: "waveform.path.ecg")
                    .accessibilityLabel(Text("menuBar.accessibility.notSetUp"))
            }
        }
        // The label is the one view that always exists, so it passes the action on to the AppKit menu.
        .onAppear { menu.openSettings = { openSettings() } }
    }
}

private struct TrafficLabel: View {
    let monitor: TrafficMonitor
    @AppStorage(MenuBarStyle.key) private var style = MenuBarStyle.graph

    var body: some View {
        Group {
            if style == .graph, let scale = monitor.scale, let image = graph(scale: scale) {
                Image(nsImage: image)
            } else {
                Text(numbers)
            }
        }
        .accessibilityLabel(accessibilityLabel)
    }

    /// The menu bar shows only text and images, so the graph is drawn as an image.
    private func graph(scale: Bandwidth) -> NSImage? {
        let renderer = ImageRenderer(content: MiniGraph(
            segments: monitor.window.segments, scale: scale, end: monitor.window.samples.last?.date ?? .now,
            isLive: monitor.isLive))
        renderer.scale = 2
        return renderer.nsImage
    }

    private var numbers: String {
        let none = String(localized: "traffic.none")
        let download = monitor.current.map { RateText.megabits($0.download) } ?? none
        let upload = monitor.current.map { RateText.megabits($0.upload) } ?? none
        return String(localized: "menuBar.numbers \(download) \(upload)")
    }

    private var accessibilityLabel: String {
        guard let current = monitor.current else {
            return monitor.isStale
                ? String(localized: "menuBar.accessibility.stale") : String(localized: "menuBar.accessibility.noConnection")
        }
        return String(localized: """
            menuBar.accessibility \(RateText.megabits(current.download)) \(RateText.megabits(current.upload))
            """)
    }
}

struct MiniGraph: View {
    let segments: [[Sample]]
    let scale: Bandwidth
    let end: Date
    let isLive: Bool

    var body: some View {
        TrafficGraph(segments: segments, scale: scale, end: end, isLive: isLive, inactiveStyle: .gray)
            .frame(width: 40, height: 18)
    }
}
