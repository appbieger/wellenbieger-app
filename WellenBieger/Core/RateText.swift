import Foundation

/// Formats bits per second as a number in Mbit/s with three digits or fewer decimals.
enum RateText {
    static func megabits(_ bitsPerSecond: Double, locale: Locale = .current) -> String {
        let value = bitsPerSecond / 1_000_000
        return value.formatted(.number.precision(.fractionLength(decimals(for: value))).locale(locale))
    }

    /// A limit such as the maximum of the graph. It doesn't change, so it drops the zeros that keep a rate steady.
    static func maximum(_ bitsPerSecond: Double, locale: Locale = .current) -> String {
        let value = bitsPerSecond / 1_000_000
        return value.formatted(.number.precision(.fractionLength(0...decimals(for: value))).locale(locale))
    }

    /// The limits are where rounding would give one more digit.
    private static func decimals(for megabits: Double) -> Int {
        megabits >= 99.95 ? 0 : megabits >= 9.995 ? 1 : 2
    }
}
