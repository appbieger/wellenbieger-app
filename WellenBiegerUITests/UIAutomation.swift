import Foundation
import XCTest

/// UI tests need macOS's Automation Mode. Where turning it on needs a password, macOS asks for it in a dialog, and
/// a run from the command line without anybody at the Mac stops there. GitHub's macOS runners allow Automation Mode
/// without a password, so the UI tests always run in CI.
enum UIAutomation {
    /// Why the UI tests can't run on this Mac, or nil if they can.
    static let unavailableReason: String? = reason(forStatus: status())

    /// Skips the test instead of waiting for a password dialog that nobody answers.
    static func skipUnlessAvailable() throws {
        if let unavailableReason { throw XCTSkip(unavailableReason) }
    }

    /// Reads the output of `automationmodetool`, for example "Automation Mode is disabled. This device REQUIRES user
    /// authentication to enable Automation Mode." If the tool is missing or says something else, the tests run.
    static func reason(forStatus status: String?) -> String? {
        guard let status = status?.lowercased() else { return nil }
        let isEnabled = status.contains("automation mode is enabled")
        let needsPassword = status.contains("requires user authentication") && !status.contains("does not require")
        guard !isEnabled, needsPassword else { return nil }
        return """
            Automation Mode needs a password on this Mac, so the UI tests would wait for a dialog. \
            Run `sudo automationmodetool enable-automationmode-without-authentication` once to run them unattended.
            """
    }

    private static func status() -> String? {
        let tool = URL(fileURLWithPath: "/usr/bin/automationmodetool")
        guard FileManager.default.isExecutableFile(atPath: tool.path) else { return nil }
        let process = Process()
        let output = Pipe()
        process.executableURL = tool
        process.standardOutput = output
        process.standardError = output
        do { try process.run() } catch { return nil }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
