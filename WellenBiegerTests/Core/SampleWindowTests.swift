import Foundation
import Testing
@testable import WellenBieger

struct SampleWindowTests {
    @Test func keepsTwentySecondsAndTheEdge() {
        let window = window((0...60).map(TimeInterval.init))
        #expect(window.samples.first?.date == date(60 - 20 - RateCalculator.maximumGap))
        #expect(window.samples.last?.date == date(60))
        #expect(window.segments.count == 1)
    }

    @Test func splitsAtGaps() {
        let window = window([0, 1, 6, 11.1, 12])
        #expect(window.segments.map { $0.map(\.date) } == [[date(0), date(1), date(6)], [date(11.1), date(12)]])
    }

    @Test func emptyWindowHasNoSegments() {
        #expect(SampleWindow().segments.isEmpty)
    }

    @Test(arguments: [2, -100] as [TimeInterval])
    func startsAgainAfterClockChange(seconds: TimeInterval) {
        #expect(window([0, 1, 2, seconds]).samples.map(\.date) == [date(seconds)])
    }

    private func window(_ seconds: [TimeInterval]) -> SampleWindow {
        seconds.reduce(into: SampleWindow()) { $0.append(Sample(date: date($1), download: 1, upload: 1)) }
    }

    private func date(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: seconds)
    }
}
