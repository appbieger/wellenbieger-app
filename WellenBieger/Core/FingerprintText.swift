import Foundation

/// Breaks a fingerprint like `AB:CD:…` into lines of eight bytes, so that it can be compared line by line and never
/// wraps inside a byte.
enum FingerprintText {
    static func lines(_ fingerprint: String) -> String {
        let bytes = fingerprint.split(separator: ":")
        return stride(from: 0, to: bytes.count, by: 8)
            .map { bytes[$0..<min($0 + 8, bytes.count)].joined(separator: ":") }
            .joined(separator: "\n")
    }
}
