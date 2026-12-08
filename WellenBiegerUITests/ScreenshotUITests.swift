import XCTest

/// Captures the screens of the user guide. CI exports them to `docs/screenshots`.
@MainActor
final class ScreenshotUITests: XCTestCase {
    override func setUp() async throws {
        try UIAutomation.skipUnlessAvailable()
    }

    func testGermanLight() { captureAll(language: "de", appearance: "light") }
    func testGermanDark() { captureAll(language: "de", appearance: "dark") }
    func testEnglishLight() { captureAll(language: "en", appearance: "light") }
    func testEnglishDark() { captureAll(language: "en", appearance: "dark") }

    private func captureAll(language: String, appearance: String) {
        let capture = { (name: String, steps: (XCUIApplication) -> XCUIElement) in
            let app = XCUIApplication()
            app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language]
            app.launchEnvironment = ["WB_SCREEN": String(name.dropFirst(3)), "WB_APPEARANCE": appearance]
            app.launch()
            let element = steps(app)
            XCTAssertTrue(element.waitForExistence(timeout: 10), name)
            // Lets animations and fonts settle.
            Thread.sleep(forTimeInterval: 1)
            let attachment = XCTAttachment(screenshot: element.screenshot())
            attachment.name = "\(language)-\(appearance)-\(name)"
            attachment.lifetime = .keepAlways
            self.add(attachment)
            app.terminate()
        }
        let popover = { (app: XCUIApplication) in
            app.openPopover()
            return app.dialogs.firstMatch
        }
        let settings = { (app: XCUIApplication) in
            app.openMenu()
            app.menuItems["showSettings"].click()
            return app.windows.firstMatch
        }

        capture("01-not-set-up", popover)
        capture("02-settings", settings)
        capture("03-certificate", settings)
        capture("04-popover", popover)
        capture("05-no-connection", popover)
        capture("06-sign-in-failed", popover)
        capture("08-fritzbox", settings)
        capture("09-general", settings)
        capture("07-menu") { app in
            app.openMenu()
            return app.menus.containing(.menuItem, identifier: "showSettings").firstMatch
        }
    }
}
