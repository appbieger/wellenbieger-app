import Foundation

/// Builds the URL of a new GitHub issue with the app and macOS versions filled in (mac-app-kit STANDARDS.md, Support).
enum Feedback {
    static func url(
        appVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
        system: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> URL {
        URL(string: "https://github.com/appbieger/wellenbieger-app/issues/new")!.appending(queryItems: [
            URLQueryItem(name: "template", value: "bug_report.yml"),
            URLQueryItem(name: "app-version", value: appVersion),
            URLQueryItem(
                name: "macos-version",
                value: "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)"),
        ])
    }
}
