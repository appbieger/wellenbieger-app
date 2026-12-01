import Foundation
import Testing
@testable import WellenBieger

struct RateTextTests {
    @Test(arguments: [
        (0, "0.00"), (4_000, "0.00"), (1_180_000, "1.18"), (9_994_000, "9.99"), (9_995_100, "10.0"),
        (42_500_000, "42.5"), (99_950_000, "100"), (987_600_000, "988"), (2_500_000_000, "2,500"),
    ] as [(Double, String)])
    func english(rate: Double, text: String) {
        #expect(RateText.megabits(rate, locale: Locale(identifier: "en_US")) == text)
    }

    @Test func german() {
        #expect(RateText.megabits(1_180_000, locale: Locale(identifier: "de_DE")) == "1,18")
    }

    @Test(arguments: [
        (25_000_000, "25"), (40_000_000, "40"), (250_000_000, "250"), (42_500_000, "42.5"), (2_500_000, "2.5"),
        (250_000, "0.25"), (937_500_000, "938"),
    ] as [(Double, String)])
    func maximum(rate: Double, text: String) {
        #expect(RateText.maximum(rate, locale: Locale(identifier: "en_US")) == text)
    }
}
