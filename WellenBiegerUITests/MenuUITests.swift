import XCTest

@MainActor
final class MenuUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    func testMenuIsGerman() {
        launch(language: "de")
        openMenu()

        XCTAssertTrue(app.menuItems["Feedback geben"].exists)
        XCTAssertTrue(app.menuItems["Beenden"].exists)
    }

    func testQuitQuitsApp() {
        launch(language: "en")
        openMenu()

        XCTAssertTrue(app.menuItems["Give feedback"].exists)
        app.menuItems["Quit"].click()

        XCTAssertTrue(app.wait(for: .notRunning, timeout: 5))
    }

    private func launch(language: String) {
        app.launchArguments = ["-AppleLanguages", "(\(language))"]
        app.launch()
    }

    /// Opens the menu. The CI runner sometimes drops the first click on the menu bar.
    private func openMenu() {
        for _ in 0..<3 {
            app.menuBars.statusItems.firstMatch.click()
            if app.menuItems.firstMatch.waitForExistence(timeout: 5) { return }
        }
    }
}
