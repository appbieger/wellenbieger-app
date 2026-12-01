import Foundation

/// Formats bits per second as a number in Mbit/s with three digits or fewer decimals.
enum RateText {
    static func megabits(_ bitsPerSecond: Double, locale: Locale = .current) -> String {
        let value = bitsPerSecond / 1_000_000
        // The limits are where rounding would give one more digit.
        let digits = value >= 99.95 ? 0 : value >= 9.995 ? 1 : 2
        return value.formatted(.number.precision(.fractionLength(digits)).locale(locale))
    }
}
