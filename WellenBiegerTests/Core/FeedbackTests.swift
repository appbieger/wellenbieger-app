import Foundation
import Testing
@testable import WellenBieger

struct FeedbackTests {
    @Test func urlPrefillsVersions() {
        let url = Feedback.url(
            appVersion: "1.0", system: OperatingSystemVersion(majorVersion: 14, minorVersion: 5, patchVersion: 1))
        #expect(url.absoluteString == "https://github.com/appbieger/wellenbieger-app/issues/new"
            + "?template=bug_report.yml&app-version=1.0&macos-version=14.5.1")
    }
}
