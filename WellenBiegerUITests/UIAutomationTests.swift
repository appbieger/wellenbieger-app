import XCTest

/// Doesn't launch the app, so it runs without Automation Mode.
final class UIAutomationTests: XCTestCase {
    func testRunsWhereNoPasswordIsNeeded() {
        XCTAssertNil(UIAutomation.reason(forStatus: """
            Automation Mode is disabled.
            This device DOES NOT REQUIRE user authentication to enable Automation Mode.
            """))
    }

    func testRunsWhereAutomationModeIsOn() {
        XCTAssertNil(UIAutomation.reason(forStatus: """
            Automation Mode is enabled.
            This device REQUIRES user authentication to enable Automation Mode.
            """))
    }

    func testSkipsWhereAPasswordIsNeeded() {
        XCTAssertNotNil(UIAutomation.reason(forStatus: """
            Automation Mode is disabled.
            This device REQUIRES user authentication to enable Automation Mode.
            """))
    }

    func testRunsWhereTheToolIsMissingOrUnclear() {
        XCTAssertNil(UIAutomation.reason(forStatus: nil))
        XCTAssertNil(UIAutomation.reason(forStatus: "Unknown option"))
    }
}
