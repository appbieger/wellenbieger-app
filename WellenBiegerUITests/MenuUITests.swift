import XCTest

@MainActor
final class MenuUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testClickOpensPopoverWithDemo() {
        launch(language: "de")
        app.openPopover()

        XCTAssertTrue(app.staticTexts["Letzte 20 Sekunden"].exists)
        XCTAssertTrue(app.staticTexts["Demo"].exists)
    }

    func testRightClickOpensMenuAndSwitchesStyle() {
        launch(language: "en")
        app.openMenu()
        XCTAssertTrue(app.menuItems["Give feedback"].exists)
        app.menuItems["Numbers"].click()

        app.openMenu()
        app.menuItems["Graph"].click()
    }

    func testMoreButtonOpensMenu() {
        launch(language: "de")
        app.openPopover()
        app.buttons["popover.more"].click()

        XCTAssertTrue(app.menuItems["Feedback geben"].waitForExistence(timeout: 5))
        app.menuItems["Beenden"].click()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 5))
    }

    func testMenuOpensSettings() {
        launch(language: "en")
        app.openMenu()
        // The app's own main menu, which is never visible, has a Settings item, too.
        XCTAssertEqual(app.menuItems["showSettings"].title, "Settings…")
        app.menuItems["showSettings"].click()

        XCTAssertTrue(app.popUpButtons["settings.menuBarStyle"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Connect"].exists)
    }

    func testQuitQuitsApp() {
        launch(language: "en")
        app.openMenu()
        app.menuItems["Quit"].click()

        XCTAssertTrue(app.wait(for: .notRunning, timeout: 5))
    }

    private func launch(language: String) {
        app.launchArguments = ["-AppleLanguages", "(\(language))"]
        app.launchEnvironment = ["WB_SCREEN": "demo"]
        app.launch()
    }
}

/// The CI runner sometimes drops the first click on the menu bar.
@MainActor
extension XCUIApplication {
    func openPopover() {
        for _ in 0..<3 {
            menuBars.statusItems.firstMatch.click()
            if dialogs.firstMatch.waitForExistence(timeout: 5) { return }
        }
        XCTFail("The popover didn't open.")
    }

    func openMenu() {
        for _ in 0..<3 {
            menuBars.statusItems.firstMatch.rightClick()
            if menuItems["showSettings"].waitForExistence(timeout: 5) { return }
        }
        XCTFail("The menu didn't open.")
    }
}
