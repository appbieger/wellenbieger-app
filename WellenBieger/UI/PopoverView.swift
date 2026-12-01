import SwiftUI

struct PopoverView: View {
    /// The graph runs one poll behind, so that new samples slide in instead of appearing.
    private static let delay: TimeInterval = 1

    let session: AppSession
    let menu: AppMenu

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let monitor = session.monitor {
            TimelineView(.animation(minimumInterval: reduceMotion ? 1 : 1.0 / 30)) { context in
                PopoverContent(
                    window: monitor.window, current: monitor.current, state: monitor.connection.state,
                    scale: monitor.scale, isDemo: monitor.isDemo, end: end(at: context.date),
                    showMenu: menu.showAtMouse)
            }
        } else {
            NotSetUpView(openSettings: menu.showSettings, startDemo: { session.isDemo = true })
        }
    }

    private func end(at date: Date) -> Date {
        #if DEBUG
        if let end = ScreenshotMode.end { return end }
        #endif
        return date - Self.delay
    }
}

/// The popover at one moment.
struct PopoverContent: View {
    let window: SampleWindow
    let current: Sample?
    let state: Connection.State?
    let scale: Bandwidth?
    let isDemo: Bool
    let end: Date
    let showMenu: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                rate("traffic.download", symbol: "arrow.down", color: Color(.download), current?.download)
                Spacer()
                rate("traffic.upload", symbol: "arrow.up", color: Color(.upload), current?.upload)
            }
            graph
                .frame(height: 160)
            HStack {
                Text("graph.title")
                if isDemo {
                    Text("demo.badge")
                        .padding(.horizontal, 6)
                        .background(.quaternary, in: Capsule())
                }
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
                    maximum(scale.download)
                    TrafficGraph(segments: window.segments, scale: scale, end: end, isLive: state == .connected)
                        .accessibilityHidden(true)
                    maximum(scale.upload)
                }
            } else if state == .connected {
                Text("graph.noScale").foregroundStyle(.secondary)
            }
            if let message = state.message {
                Label(message.text, systemImage: message.symbol)
                    .padding(8)
                    .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func maximum(_ rate: Double) -> some View {
        Text("graph.maximum \(RateText.megabits(rate, locale: locale))")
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
