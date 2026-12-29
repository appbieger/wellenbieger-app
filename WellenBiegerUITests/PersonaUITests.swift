import AppKit
import XCTest

/// Walks through the real app like a user. Runs only on the branch that has the mock router.
@MainActor
final class PersonaUITests: XCTestCase {
    private var app = XCUIApplication()
    private var step = 0

    override func setUp() async throws { continueAfterFailure = true }

    private func say(_ text: String) { print("PERSONA| \(text)") }

    /// Every visible text, field, and button, plus a picture for the log.
    private func look(_ title: String, picture: Bool = true) {
        step += 1
        say("=== \(name) \(step): \(title)")
        let windows = app.windows.count, dialogs = app.dialogs.count
        say("windows=\(windows) dialogs=\(dialogs) sheets=\(app.sheets.count)")
        let root: XCUIElement? = windows > 0 ? app.windows.firstMatch : dialogs > 0 ? app.dialogs.firstMatch : nil
        for bundle in ["com.apple.UserNotificationCenter"] {
            let other = XCUIApplication(bundleIdentifier: bundle)
            guard other.state == .runningForeground || other.state == .runningBackground else { continue }
            for text in other.dialogs.staticTexts.allElementsBoundByIndex { say("  SYSTEM \(bundle): \(text.value ?? "") \(text.label)") }
            for button in other.dialogs.buttons.allElementsBoundByIndex { say("  SYSTEM button: \(button.label)") }
        }
        guard let root else { if picture { shoot(XCUIScreen.main.screenshot(), title) }; return }
        for element in root.descendants(matching: .any).allElementsBoundByIndex {
            let interesting: [XCUIElement.ElementType] = [
                .staticText, .button, .textField, .secureTextField, .switch, .checkBox, .menuButton, .popUpButton, .progressIndicator]
            guard interesting.contains(element.elementType) else { continue }
            if element.identifier.hasPrefix("_XCUI") { continue }
            say("  [\(element.elementType.rawValue)] label='\(element.label)' value='\(element.value ?? "")' id='\(element.identifier)' enabled=\(element.isEnabled)")
        }
        if picture { shoot(XCUIScreen.main.screenshot(), title) }
    }

    private func shoot(_ shot: XCUIScreenshot, _ title: String) {
        let source = shot.image
        let factor = min(1, 800 / source.size.width)
        let size = NSSize(width: source.size.width * factor, height: source.size.height * factor)
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        source.draw(in: NSRect(origin: .zero, size: size))
        NSGraphicsContext.restoreGraphicsState()
        guard let data = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.6]) else { return }
        let text = data.base64EncodedString()
        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(index, offsetBy: 3000, limitedBy: text.endIndex) ?? text.endIndex
            print("PICTURE|\(step)|\(name.filter(\.isLetter))|\(text[index..<next])")
            index = next
        }
    }

    private func router(_ mode: String) {
        let done = expectation(description: mode)
        URLSession.shared.dataTask(with: URL(string: "http://127.0.0.1:9099/\(mode)")!) { _, response, error in
            print("PERSONA| router -> \(mode): \(error.map { "\($0)" } ?? "ok")")
            done.fulfill()
        }.resume()
        wait(for: [done], timeout: 10)
    }

    private func launch(_ environment: [String: String] = [:], more: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(de)", "-AppleLocale", "de"] + more
        app.launchEnvironment = environment
        app.launch()
        sleep(2)
    }

    /// macOS asks once for the local network.
    private func allowLocalNetwork() {
        dismissPythonPrompt()
        let center = XCUIApplication(bundleIdentifier: "com.apple.UserNotificationCenter")
        for label in ["Allow", "OK"] {
            let button = center.buttons[label].firstMatch
            if button.waitForExistence(timeout: 1) { say("system prompt: \(label)"); button.click(); sleep(1); return }
        }
        say("no system prompt")
    }

    /// The first version of the mock router made macOS ask for Python.
    private func dismissPythonPrompt() {
        let center = XCUIApplication(bundleIdentifier: "com.apple.UserNotificationCenter")
        guard center.state != .notRunning else { return }
        let dialog = center.dialogs.firstMatch
        guard dialog.exists, dialog.staticTexts.allElementsBoundByIndex.contains(where: { "\($0.value ?? "")".contains("Python") }) else { return }
        say(center.debugDescription)
        for button in dialog.buttons.allElementsBoundByIndex where button.label.hasPrefix("Don") || button.title.hasPrefix("Don") {
            button.click()
            say("Python: not allowed")
            sleep(1)
            return
        }
    }

    /// Removes what an earlier run left.
    private func cleanUp() {
        dismissPythonPrompt()
        // An earlier run clicked on the Dock, which covered a button, and opened other apps.
        for other in NSWorkspace.shared.runningApplications where other.activationPolicy == .regular {
            let id = other.bundleIdentifier ?? "?"
            say("running app: \(id)")
            if ["com.apple.games", "com.apple.AppStore", "com.apple.Music", "com.apple.TV"].contains(id) { XCUIApplication(bundleIdentifier: id).terminate() }
        }
        launch()
        openSettings()
        app.toolbars.buttons["Allgemein"].firstMatch.click()
        sleep(1)
        app.buttons["settings.reset"].firstMatch.click()
        sleep(1)
        app.buttons["Zurücksetzen"].firstMatch.click()
        sleep(1)
        app.terminate()
    }

    private func openSettings() {
        app.openMenu()
        app.menuItems["showSettings"].click()
        sleep(1)
    }

    private func add(_ kind: String) {
        app.descendants(matching: .any)["settings.add"].firstMatch.click()
        sleep(1)
        let item = app.menuItems["\(kind) …"].firstMatch
        say("menu item \(kind): \(item.exists)")
        if item.exists { item.click() }
        sleep(1)
    }

    private func type(_ text: String, into field: XCUIElement) {
        field.click()
        field.typeKey("a", modifierFlags: .command)
        field.typeText(text)
    }

    private func ok() { app.buttons["settings.ok"].firstMatch.click() }

    private func reset() {
        app.toolbars.buttons["Allgemein"].firstMatch.click()
        sleep(1)
        app.buttons["settings.reset"].firstMatch.click()
        sleep(1)
        look("Zurücksetzen: Rückfrage")
        app.buttons["Zurücksetzen"].firstMatch.click()
        sleep(2)
        look("nach dem Zurücksetzen")
    }

    func skip1NewUserWithFritzBox() {
        router("ok")
        cleanUp()
        launch()
        look("erster Start, nichts angeklickt")
        app.openPopover()
        look("Popover beim ersten Start")
        app.buttons["Verbindung hinzufügen …"].firstMatch.click()
        sleep(1)
        look("nach Verbindung hinzufügen …")
        add("FRITZ!Box")
        look("neue FRITZ!Box")
        ok()
        sleep(1)
        look("eine Sekunde nach Hinzufügen, fritz.box", picture: false)
        sleep(8)
        look("fritz.box nach 9 Sekunden")
        allowLocalNetwork()
        app.activate()
        sleep(1)
        look("nach der Frage von macOS")
        let address = app.sheets.textFields.firstMatch
        type("https://localhost:49443/#/", into: address)
        ok()
        sleep(3)
        look("Adresse aus dem Browser kopiert")
        look("Zertifikat")
        app.buttons["Zertifikat vertrauen"].firstMatch.click()
        sleep(6)
        look("6 Sekunden nach Vertrauen: ist das Fenster noch offen?")
        if app.sheets.count > 0 { ok() }
        sleep(5)
        look("Liste danach")
        app.typeKey("w", modifierFlags: .command)
        sleep(1)
        app.openPopover()
        sleep(4)
        look("Popover verbunden")

        app.terminate()
        launch()
        app.openPopover()
        sleep(9)
        look("nach dem Neustart")
        for mode in ["down", "ok", "renewed", "upnpoff", "other"] {
            router(mode)
            sleep(12)
            look("Router: \(mode)")
        }
        app.buttons["popover.check"].firstMatch.click()
        sleep(2)
        look("fremdes Zertifikat, Verbindung prüfen")
        app.buttons["Abbrechen"].firstMatch.click()
        router("ok")
        sleep(5)
        app.typeKey("w", modifierFlags: .command)
        sleep(1)

        // Opened again from the Finder or Launchpad while it runs, as when the icon is hidden.
        say("windows before reopen: \(app.windows.count)")
        let url = NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.appbieger.WellenBieger" }?.bundleURL
        if let url {
            NSWorkspace.shared.openApplication(at: url, configuration: .init()) { _, error in
                print("PERSONA| reopen: \(error.map { "\($0)" } ?? "ok")")
            }
        }
        sleep(4)
        look("App im Finder noch einmal geöffnet")
        say("windows after reopen: \(app.windows.count)")
        if app.windows.count == 0 { openSettings() }
        reset()
        app.typeKey("w", modifierFlags: .command)
        sleep(1)
        app.openPopover()
        look("Popover nach dem Zurücksetzen")
        app.buttons["Verbindung hinzufügen …"].firstMatch.click()
        sleep(1)
        look("welcher Reiter nach dem Zurücksetzen?")
    }

    func skip2UniFi() {
        router("ok")
        cleanUp()
        launch()
        openSettings()
        look("Einstellungen")
        app.toolbars.buttons["Verbindungen"].firstMatch.click()
        sleep(1)
        add("UniFi")
        look("neue UniFi-Konsole")
        let address = app.sheets.textFields.firstMatch
        type("https://localhost:8443/network/default/dashboard", into: address)
        let key = app.sheets.secureTextFields.firstMatch
        type("bad", into: key)
        ok()
        sleep(3)
        look("UniFi-Adresse aus dem Browser")
        app.buttons["Zertifikat vertrauen"].firstMatch.click()
        sleep(4)
        look("falscher Schlüssel")
        type("good", into: app.sheets.secureTextFields.firstMatch)
        let numbers = app.sheets.textFields
        say("text fields: \(numbers.count)")
        // Without Return after the last value, as most people do.
        type("250", into: numbers.element(boundBy: numbers.count - 2))
        type("40", into: numbers.element(boundBy: numbers.count - 1))
        look("Werte eingetippt")
        ok()
        sleep(5)
        look("richtiger Schlüssel")
        if app.sheets.count > 0 {
            if app.buttons["Zertifikat vertrauen"].exists { app.buttons["Zertifikat vertrauen"].firstMatch.click(); sleep(4) }
            look("nach zweitem Zertifikat")
            if app.sheets.count > 0 { ok() }
        }
        sleep(2)
        app.typeKey("w", modifierFlags: .command)
        sleep(1)
        app.openPopover()
        sleep(3)
        look("Popover UniFi")
        if !app.buttons["popover.editScale"].firstMatch.exists {
            say("no button for the bandwidth")
            app.buttons["popover.settings"].firstMatch.click()
            sleep(2)
            look("Zahnrad: Popover weg?")
            app.toolbars.buttons["Verbindungen"].firstMatch.click()
            sleep(1)
            app.buttons["UniFi, Details"].firstMatch.click()
            sleep(2)
            look("gespeicherte Bandbreite")
            app.buttons["Abbrechen"].firstMatch.click()
            sleep(1)
            return reset()
        }
        app.buttons["popover.editScale"].firstMatch.click()
        sleep(2)
        look("Bandbreite eintragen")
        let fields = app.sheets.textFields
        say("fields: \(fields.count)")
        type("250", into: fields.element(boundBy: fields.count - 2))
        type("40", into: fields.element(boundBy: fields.count - 1))
        ok()
        sleep(3)
        app.typeKey("w", modifierFlags: .command)
        sleep(1)
        app.openPopover()
        sleep(3)
        look("Graph mit eingetragener Bandbreite")
        app.buttons["popover.settings"].firstMatch.click()
        sleep(1)
        reset()
    }

    func skip3Demo() {
        cleanUp()
        launch()
        app.openPopover()
        app.descendants(matching: .any)["Demo starten"].firstMatch.click()
        sleep(5)
        look("Demo läuft")
        app.buttons["popover.settings"].firstMatch.click()
        sleep(1)
        look("Zahnrad aus der Demo")
        reset()
    }

    /// Clicks only what isn't behind the Dock.
    private func press(_ name: String) {
        let button = app.buttons[name].firstMatch
        guard button.exists else { return say("MISSING \(name)") }
        say("press \(name): bottom=\(button.frame.maxY) screen=\(NSScreen.main!.frame.height) visible=\(NSScreen.main!.visibleFrame)")
        if button.frame.maxY > NSScreen.main!.frame.height - NSScreen.main!.visibleFrame.minY {
            XCTFail("\(name) is behind the Dock")
            return app.typeKey(name == "Abbrechen" ? .escape : .return, modifierFlags: [])
        }
        button.click()
    }

    func skip4GuidedStart() {
        router("ok")
        cleanUp()
        // A string in place of the stored list looks like an app that never ran.
        launch(more: ["-connections", "none"])
        look("allererster Start, nichts angeklickt")
        app.terminate()
        launch()
        look("zweiter Start, nichts angeklickt")
        app.openPopover()
        look("Popover ohne Verbindung")
        press("FRITZ!Box …")
        sleep(2)
        look("FRITZ!Box direkt aus dem Popover")
        press("Abbrechen")
        sleep(1)
        app.typeKey("w", modifierFlags: .command)
        app.openPopover()
        app.descendants(matching: .any)["Demo starten"].firstMatch.click()
        sleep(5)
        look("Demo mit Weg zum eigenen Router")
        app.descendants(matching: .any)["popover.connect"].firstMatch.click()
        sleep(1)
        look("Menü in der Demo")
        app.menuItems["UniFi …"].firstMatch.click()
        sleep(2)
        look("UniFi aus der Demo")
        type("localhost:8443", into: app.sheets.textFields.firstMatch)
        type("bad", into: app.sheets.secureTextFields.firstMatch)
        press("settings.ok")
        sleep(3)
        look("Zertifikat")
        press("Zertifikat vertrauen")
        sleep(4)
        look("falscher Schlüssel")
        type("good", into: app.sheets.secureTextFields.firstMatch)
        press("settings.ok")
        sleep(5)
        look("richtiger Schlüssel: keine zweite Frage")
        press("UniFi, Details")
        sleep(2)
        look("bestehende UniFi-Verbindung")
        app.sheets.scrollViews.firstMatch.scroll(byDeltaX: 0, deltaY: -400)
        sleep(1)
        look("nach unten gescrollt")
        press("Abbrechen")
        sleep(1)

        add("FRITZ!Box")
        type("localhost:49443", into: app.sheets.textFields.firstMatch)
        press("settings.ok")
        sleep(3)
        press("Zertifikat vertrauen")
        sleep(5)
        look("alle drei verbunden")
        router("other")
        sleep(12)
        press("FRITZ!Box, Details")
        sleep(2)
        look("anderes Zertifikat")
        press("Abbrechen")
        sleep(1)
        router("ok")
        reset()
        press("settings.quit")
        say("quit: \(app.wait(for: .notRunning, timeout: 5))")
    }

    /// Another app with a window is active, and the app starts as from the Finder, not through the test runner.
    func test5FirstStartInFront() {
        router("ok")
        cleanUp()
        let url = Bundle(for: PersonaUITests.self).bundleURL
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("WellenBieger.app")
        say("app: \(url.path) \(FileManager.default.fileExists(atPath: url.path))")
        let finder = XCUIApplication(bundleIdentifier: "com.apple.finder")
        finder.activate()
        finder.typeKey("n", modifierFlags: .command)
        sleep(2)
        shoot(XCUIScreen.main.screenshot(), "Finder")
        step += 1
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = ["-AppleLanguages", "(de)", "-connections", "none"]
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            print("PERSONA| open: \(error.map { "\($0)" } ?? "ok")")
        }
        sleep(4)
        app = XCUIApplication()
        say("front: \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?") windows=\(app.windows.count) state=\(app.state.rawValue)")
        shoot(XCUIScreen.main.screenshot(), "erster Start vor dem Finder")
        app.terminate()
        finder.activate()
        finder.typeKey("w", modifierFlags: .command)
    }
}
