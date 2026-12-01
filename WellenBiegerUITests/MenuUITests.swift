import XCTest

@MainActor
final class MenuUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testClickOpensPopoverInDemoMode() {
        launch(language: "de")
        openPopover()

        XCTAssertTrue(app.staticTexts["Letzte 20 Sekunden"].exists)
        XCTAssertTrue(app.staticTexts["Demo"].exists)
    }

    func testRightClickOpensMenuAndSwitchesStyle() {
        launch(language: "en")
        openMenu()
        XCTAssertTrue(app.menuItems["Give feedback"].exists)
        app.menuItems["Numbers"].click()

        openMenu()
        app.menuItems["Graph"].click()
    }

    func testMoreButtonOpensMenu() {
        launch(language: "de")
        openPopover()
        app.buttons["popover.more"].click()

        XCTAssertTrue(app.menuItems["Feedback geben"].waitForExistence(timeout: 5))
        app.menuItems["Beenden"].click()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 5))
    }

    func testMenuOpensSettings() {
        launch(language: "en")
        openMenu()
        // The app's own main menu, which is never visible, has a Settings item, too.
        XCTAssertEqual(app.menuItems["showSettings"].title, "Settings…")
        app.menuItems["showSettings"].click()

        XCTAssertTrue(app.switches["settings.demo"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Connect"].exists)
    }

    func testQuitQuitsApp() {
        launch(language: "en")
        openMenu()
        app.menuItems["Quit"].click()

        XCTAssertTrue(app.wait(for: .notRunning, timeout: 5))
    }

    private var statusItem: XCUIElement { app.menuBars.statusItems.firstMatch }

    private func launch(language: String) {
        app.launchArguments = ["-AppleLanguages", "(\(language))", "-isDemo", "YES"]
        app.launch()
    }

    /// The CI runner sometimes drops the first click on the menu bar.
    private func openPopover() {
        for _ in 0..<3 {
            statusItem.click()
            if app.buttons["popover.more"].waitForExistence(timeout: 5) { return }
        }
        XCTFail("The popover didn't open.")
    }

    private func openMenu() {
        for _ in 0..<3 {
            statusItem.rightClick()
            if app.menuItems["Quit"].waitForExistence(timeout: 5) { return }
        }
        XCTFail("The menu didn't open.")
    }
}
