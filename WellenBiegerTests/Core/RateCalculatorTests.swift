import Foundation
import Testing
@testable import WellenBieger

struct RateCalculatorTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private var calculator = RateCalculator(pointOfView: .internetLine)

    @Test mutating func rateIsConvertedToBits() {
        #expect(rate(1_000, 250) == Sample(date: start, download: 8_000, upload: 2_000))
    }

    @Test mutating func devicePortSwapsDownloadAndUpload() {
        calculator = RateCalculator(pointOfView: .devicePort)
        #expect(rate(1_000, 250) == Sample(date: start, download: 2_000, upload: 8_000))
        #expect(counter(0, 0, at: 0) == nil)
        #expect(counter(1_000, 250, at: 1) == Sample(date: start + 1, download: 2_000, upload: 8_000))
    }

    @Test(arguments: [-1, .nan, .infinity])
    func invalidRateGivesNoSample(value: Double) {
        var calculator = calculator
        #expect(calculator.sample(for: Reading(date: start, value: .rate(received: value, transmitted: 0))) == nil)
        #expect(calculator.sample(for: Reading(date: start, value: .rate(received: 0, transmitted: value))) == nil)
    }

    @Test mutating func counterGivesRateFromSecondReadingOn() {
        #expect(counter(1_000, 500, at: 0) == nil)
        #expect(counter(5_000, 1_500, at: 2) == Sample(date: start + 2, download: 16_000, upload: 4_000))
        #expect(counter(5_000, 2_000, at: 3) == Sample(date: start + 3, download: 0, upload: 4_000))
    }

    @Test mutating func counterKeepsPrecisionForLargeValues() {
        #expect(counter(.max - 1, .max - 1, at: 0) == nil)
        #expect(counter(.max, .max, at: 1) == Sample(date: start + 1, download: 8, upload: 8))
    }

    @Test(arguments: [(10, 600), (2_000, 10)] as [(UInt64, UInt64)])
    func counterStartsAgainAfterReset(received: UInt64, transmitted: UInt64) {
        var tests = self
        #expect(tests.counter(1_000, 500, at: 0) == nil)
        #expect(tests.counter(received, transmitted, at: 1) == nil)
        #expect(tests.counter(received + 100, transmitted + 50, at: 2)
            == Sample(date: start + 2, download: 800, upload: 400))
    }

    @Test mutating func counterStartsAgainAfterGap() {
        #expect(counter(0, 0, at: 0) == nil)
        #expect(counter(500, 500, at: RateCalculator.maximumGap) != nil)
        #expect(counter(1_000, 1_000, at: 2 * RateCalculator.maximumGap + 0.1) == nil)
        #expect(counter(1_100, 1_050, at: 2 * RateCalculator.maximumGap + 1.1) != nil)
    }

    @Test(arguments: [0, -3_600])
    func counterStartsAgainAfterClockChange(seconds: TimeInterval) {
        var tests = self
        #expect(tests.counter(0, 0, at: 0) == nil)
        #expect(tests.counter(100, 100, at: seconds) == nil)
        #expect(tests.counter(200, 150, at: seconds + 1)
            == Sample(date: start + seconds + 1, download: 800, upload: 400))
    }

    @Test mutating func repeatedRateEndsAfterTheMaximumGap() {
        for second in 0...5 { #expect(rate(1_000, 250, at: Double(second)) != nil) }
        for second in 6...30 { #expect(rate(1_000, 250, at: Double(second)) == nil) }
        #expect(rate(2_000, 250, at: 31) == Sample(date: start + 31, download: 16_000, upload: 2_000))
        #expect(rate(2_000, 250, at: 36) != nil)
    }

    @Test mutating func idleLineKeepsItsRate() {
        for second in 0...30 {
            #expect(rate(0, 0, at: Double(second)) == Sample(date: start + Double(second), download: 0, upload: 0))
        }
    }

    /// Measured on a UDM Pro: the counters stood still for 45 seconds and then jumped.
    @Test mutating func counterThatStoodStillGivesNoPeak() {
        #expect(counter(0, 0, at: 0) == nil)
        #expect(counter(1_000, 1_000, at: 1) != nil)
        for second in 2...45 { #expect(counter(1_000, 1_000, at: Double(second)) == nil) }
        #expect(counter(56_000_000, 49_000_000, at: 46) == nil)
        #expect(counter(56_001_000, 49_000_500, at: 47) == Sample(date: start + 47, download: 8_000, upload: 4_000))
    }

    @Test mutating func counterSpreadsAShortPauseOverItsDuration() {
        #expect(counter(0, 0, at: 0) == nil)
        #expect(counter(0, 0, at: 1) == nil)
        #expect(counter(2_000, 1_000, at: 2) == Sample(date: start + 2, download: 8_000, upload: 4_000))
    }

    private mutating func rate(_ received: Double, _ transmitted: Double, at seconds: TimeInterval = 0) -> Sample? {
        calculator.sample(for: Reading(
            date: start + seconds, value: .rate(received: received, transmitted: transmitted)))
    }

    private mutating func counter(_ received: UInt64, _ transmitted: UInt64, at seconds: TimeInterval) -> Sample? {
        calculator.sample(for: Reading(
            date: start + seconds, value: .counter(received: received, transmitted: transmitted)))
    }
}
