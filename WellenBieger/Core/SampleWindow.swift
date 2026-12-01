import Foundation

/// The samples of the last 20 seconds.
struct SampleWindow: Equatable, Sendable {
    static let duration: TimeInterval = 20

    private(set) var samples: [Sample] = []

    /// The samples, split where a gap is too long to draw a line across.
    var segments: [[Sample]] {
        samples.reduce(into: []) { segments, sample in
            if let last = segments.last?.last,
                sample.date.timeIntervalSince(last.date) <= RateCalculator.maximumGap {
                segments[segments.count - 1].append(sample)
            } else {
                segments.append([sample])
            }
        }
    }

    mutating func append(_ sample: Sample) {
        // The clock was changed, so the older samples have no place on the time axis any more.
        if let last = samples.last, sample.date <= last.date { samples = [] }
        samples.append(sample)
        // Older samples stay long enough for the line to reach the edge of the graph.
        let oldest = sample.date - Self.duration - RateCalculator.maximumGap
        samples.removeAll { $0.date < oldest }
    }
}
