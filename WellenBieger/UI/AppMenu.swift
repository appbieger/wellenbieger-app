import AppKit

/// The menu of the menu bar item, which a right-click opens. The menu bar style is a setting.
@MainActor
final class AppMenu: NSObject {
    /// `nil` until the label in the menu bar exists, which passes it on.
    var openSettings: (() -> Void)? {
        didSet { if isWaitingForSettings { showSettings() } }
    }
    /// The settings were asked for before they could open, as on the first start.
    private var isWaitingForSettings = false
    private var monitor: Any?

    /// `MenuBarExtra` has no menu for the right mouse button, so the app handles clicks on its status item itself.
    func handleRightClicks() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { [weak self] event in
            let isSecondary = event.type == .rightMouseDown || event.modifierFlags.contains(.control)
            guard isSecondary, let self, let window = event.window, window.level == .statusBar,
                let view = window.contentView
            else { return event }
            NSMenu.popUpContextMenu(makeMenu(), with: event, for: view)
            return nil
        }
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.appearance = NSApp.appearance
        menu.addItem(NSMenuItem(
            title: String(localized: "menu.settings"), action: #selector(showSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(
            title: String(localized: "menu.feedback"), action: #selector(giveFeedback), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: String(localized: "menu.quit"), action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items { item.target = self }
        return menu
    }

    /// Without a Dock icon, the app has to come to the front itself.
    @objc func showSettings() {
        isWaitingForSettings = openSettings == nil
        guard let openSettings else { return }
        NSApp.activate()
        openSettings()
        // While the app starts, macOS may leave another one active, whose windows would cover the settings.
        DispatchQueue.main.async {
            NSApp.activate()
            NSApp.windows.first { $0.isVisible && $0.canBecomeMain }?.orderFrontRegardless()
        }
    }

    @objc func giveFeedback() {
        NSWorkspace.shared.open(Feedback.url())
    }

    @objc func quit() {
        NSApplication.shared.terminate(nil)
    }
}
