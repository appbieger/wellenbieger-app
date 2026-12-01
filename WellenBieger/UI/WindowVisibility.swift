import SwiftUI

/// Reports whether the window is on screen. A `MenuBarExtra` keeps its views after the popover closes, and an animation
/// would go on.
struct WindowVisibility: NSViewRepresentable {
    let onChange: (Bool) -> Void

    func makeNSView(context: Context) -> NSView { ObserverView(onChange: onChange) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class ObserverView: NSView {
        private let onChange: (Bool) -> Void

        init(onChange: @escaping (Bool) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            NotificationCenter.default.removeObserver(self)
            guard let window else { return }
            NotificationCenter.default.addObserver(
                self, selector: #selector(report), name: NSWindow.didChangeOcclusionStateNotification, object: window)
            report()
        }

        @objc private func report() {
            guard let window else { return }
            onChange(window.occlusionState.contains(.visible))
        }
    }
}
