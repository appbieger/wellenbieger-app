import SwiftUI

/// Makes a view as high as its content, up to a maximum. A `Form` above the maximum then scrolls.
struct CappedHeight: Layout {
    let maximum: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let ideal = content.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: ideal.width, height: min(ideal.height, maximum))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Reports how high a sheet can be from its top edge down to the Dock. macOS lets a sheet grow behind the Dock.
struct SheetRoom: NSViewRepresentable {
    let onChange: (CGFloat) -> Void

    func makeNSView(context: Context) -> NSView { ObserverView(onChange: onChange) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class ObserverView: NSView {
        private let onChange: (CGFloat) -> Void
        private var room: CGFloat?

        init(onChange: @escaping (CGFloat) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            NotificationCenter.default.removeObserver(self)
            guard let window else { return }
            for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification, NSWindow.didBecomeKeyNotification] {
                NotificationCenter.default.addObserver(self, selector: #selector(report), name: name, object: window)
            }
        }

        @objc private func report() {
            // The top edge is where the sheet hangs. Before that, its place says nothing.
            guard let window, window.sheetParent != nil, let screen = window.screen else { return }
            let new = (window.frame.maxY - screen.visibleFrame.minY - 8).rounded(.down)
            guard new != room else { return }
            room = new
            onChange(new)
        }
    }
}
