import XCTest

@MainActor
final class MenuUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        try UIAutomation.skipUnlessAvailable()
        continueAfterFailure = false
    }

    func testClickOpensPopoverWithDemo() {
        launch(language: "de")
        app.openPopover()

        XCTAssertTrue(app.staticTexts["Demo"].exists)
        XCTAssertTrue(app.buttons["popover.settings"].exists)
    }

    func testRightClickOpensMenuWithoutStyles() {
        launch(language: "en")
        app.openMenu()
        XCTAssertTrue(app.menuItems["Give Feedback"].exists)
        // The style is a setting.
        XCTAssertFalse(app.menuItems["Numbers"].exists)
    }

    func testSettingsButtonOpensSettings() {
        launch(language: "de")
        app.openPopover()
        app.buttons["popover.settings"].click()

        XCTAssertTrue(app.popUpButtons["settings.menuBarStyle"].waitForExistence(timeout: 5))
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

    func testDemoLeadsToANewConnection() {
        launch(language: "de")
        app.openPopover()
        let connect = app.descendants(matching: .any)["popover.connect"].firstMatch
        XCTAssertTrue(connect.waitForExistence(timeout: 5))
        connect.click()
        app.menuItems["FRITZ!Box …"].firstMatch.click()

        XCTAssertTrue(app.sheets.buttons["settings.ok"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.sheets.buttons["settings.ok"].isHittable)
    }

    func testQuitInSettingsQuitsApp() {
        launch(language: "en")
        app.openMenu()
        app.menuItems["showSettings"].click()
        let quit = app.buttons["settings.quit"]
        XCTAssertTrue(quit.waitForExistence(timeout: 5))
        quit.click()

        XCTAssertTrue(app.wait(for: .notRunning, timeout: 5))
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
