import AppKit
import XCTest

/// Captures the app for the App Store screenshots. Runs only through `fastlane/store-screenshots.sh` on a Retina Mac.
@MainActor
final class StoreScreenshotUITests: XCTestCase {
    func testGerman() throws { try captureAll(language: "de") }
    func testEnglish() throws { try captureAll(language: "en") }

    private func captureAll(language: String) throws {
        let environment = ProcessInfo.processInfo.environment
        // Xcode passes `TEST_RUNNER_` variables to the test runner without the prefix.
        try XCTSkipUnless(
            environment["STORE_SCREENSHOTS"] == "1" || environment["TEST_RUNNER_STORE_SCREENSHOTS"] == "1",
            "Set TEST_RUNNER_STORE_SCREENSHOTS=1, or run fastlane/store-screenshots.sh.")

        capture("popover", screen: "popover", language) { app in
            app.openPopover()
            return app.dialogs.firstMatch
        }
        capture("menu", screen: "popover", language) { app in
            // The right-click menu, like the More button opens it, but with the pointer outside the menu.
            app.openMenu()
            return app.menus.containing(.menuItem, identifier: "showSettings").firstMatch
        }
        capture("menubar", screen: "popover", language) { app in
            app.menuBars.statusItems.firstMatch
        }
        capture("settings", screen: "settings", language) { app in
            app.openMenu()
            app.menuItems["showSettings"].click()
            return app.windows.firstMatch
        }
        capture("certificate", screen: "certificate", language) { app in
            app.openMenu()
            app.menuItems["showSettings"].click()
            return app.windows.firstMatch
        }
    }

    private func capture(
        _ name: String, screen: String, _ language: String,
        element: (XCUIApplication) -> XCUIElement
    ) {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-AppleLocale", language]
        app.launchEnvironment = ["WB_SCREEN": screen, "WB_APPEARANCE": "light"]
        app.launch()
        let element = element(app)
        XCTAssertTrue(element.waitForExistence(timeout: 10), name)
        // Lets animations and fonts settle, and lets notification banners disappear. They would show up in the capture
        // and can contain private names.
        Thread.sleep(forTimeInterval: 6)
        let screenshot = element.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "store-\(language)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
        assertRetina(screenshot, element: element, name: name)
        app.terminate()
    }

    /// The App Store rejects 1x images, and the user guide captures from the CI runner are 1x.
    private func assertRetina(_ screenshot: XCUIScreenshot, element: XCUIElement, name: String) {
        guard let pixels = NSBitmapImageRep(data: screenshot.pngRepresentation) else {
            return XCTFail("\(name): the capture is not a bitmap.")
        }
        XCTAssertGreaterThanOrEqual(
            Double(pixels.pixelsWide), element.frame.width * 1.9,
            "\(name): the capture is \(pixels.pixelsWide) px wide, not 2x. Use a Retina Mac.")
    }
}
