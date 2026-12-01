import Testing
@testable import WellenBieger

struct FingerprintTextTests {
    @Test func sha256GivesFourLinesOfEightBytes() {
        let bytes = (0..<32).map { String(format: "%02X", $0) }
        let lines = FingerprintText.lines(bytes.joined(separator: ":")).split(separator: "\n")
        #expect(lines.count == 4)
        #expect(lines.first == "00:01:02:03:04:05:06:07")
        #expect(lines.last == "18:19:1A:1B:1C:1D:1E:1F")
    }

    @Test func keepsAShortLastLine() {
        #expect(FingerprintText.lines("AA:BB:CC:DD:EE:FF:00:11:22") == "AA:BB:CC:DD:EE:FF:00:11\n22")
    }
}
