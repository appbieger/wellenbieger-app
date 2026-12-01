import AppKit

/// The menu of the menu bar item: a right-click or the More button opens it.
@MainActor
final class AppMenu: NSObject {
    var openSettings: () -> Void = {}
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

    /// Opens the menu in the popover.
    func showAtMouse() {
        guard let view = NSApp.keyWindow?.contentView, let window = view.window else { return }
        let point = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
        makeMenu().popUp(positioning: nil, at: point, in: view)
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.appearance = NSApp.appearance
        for style in MenuBarStyle.allCases {
            let item = NSMenuItem(title: style.title, action: #selector(selectStyle), keyEquivalent: "")
            item.representedObject = style.rawValue
            item.state = style == .current ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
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
        NSApp.activate()
        openSettings()
    }

    @objc private func selectStyle(_ item: NSMenuItem) {
        UserDefaults.standard.set(item.representedObject, forKey: MenuBarStyle.key)
    }

    @objc private func giveFeedback() {
        NSWorkspace.shared.open(Feedback.url())
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}
