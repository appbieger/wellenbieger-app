import Foundation

/// A raw measurement from a device.
struct Reading: Equatable, Sendable {
    enum Value: Equatable, Sendable {
        /// Bytes per second, calculated by the device.
        case rate(received: Double, transmitted: Double)
        /// Bytes since the device started counting.
        case counter(received: UInt64, transmitted: UInt64)
    }

    let date: Date
    let value: Value
}

/// The traffic of a stream at one moment, in bits per second.
struct Sample: Equatable, Sendable {
    let date: Date
    let download: Double
    let upload: Double
}

/// Turns the readings of one stream into samples.
struct RateCalculator {
    /// The longest time between two counter readings that still gives a live rate. A longer average would hide peaks.
    static let maximumGap: TimeInterval = 5

    private let pointOfView: Stream.PointOfView
    private var previous: (date: Date, received: UInt64, transmitted: UInt64)?
    /// The value the device reports, and since when.
    private var unchanged: (since: Date, value: Reading.Value)?

    init(pointOfView: Stream.PointOfView) {
        self.pointOfView = pointOfView
    }

    /// Returns `nil` if the reading gives no rate: an invalid or outdated value, or a counter without a usable previous
    /// reading.
    mutating func sample(for reading: Reading) -> Sample? {
        if let unchanged, unchanged.value == reading.value, reading.date >= unchanged.since {
            switch reading.value {
            // A device that stopped counting looks the same as a line without traffic, which a WAN line never is.
            case .counter: return nil
            // Devices repeat a rate for a moment. A long repetition means that they stopped measuring.
            case .rate(let received, let transmitted):
                let isIdle = received == 0 && transmitted == 0
                if !isIdle, reading.date.timeIntervalSince(unchanged.since) > Self.maximumGap { return nil }
            }
        } else {
            unchanged = (reading.date, reading.value)
        }
        switch reading.value {
        case .rate(let received, let transmitted):
            return sample(date: reading.date, received: received, transmitted: transmitted)

        case .counter(let received, let transmitted):
            let current = (date: reading.date, received: received, transmitted: transmitted)
            guard let previous else {
                self.previous = current
                return nil
            }
            let seconds = current.date.timeIntervalSince(previous.date)
            // After a gap, a counter reset, or a clock change, counting starts again from this reading.
            self.previous = current
            guard seconds > 0, seconds <= Self.maximumGap,
                received >= previous.received, transmitted >= previous.transmitted
            else { return nil }
            return sample(
                date: reading.date,
                received: Double(received - previous.received) / seconds,
                transmitted: Double(transmitted - previous.transmitted) / seconds)
        }
    }

    private func sample(date: Date, received: Double, transmitted: Double) -> Sample? {
        guard received.isFinite, transmitted.isFinite, received >= 0, transmitted >= 0 else { return nil }
        let (download, upload) = switch pointOfView {
        case .internetLine: (received, transmitted)
        case .devicePort: (transmitted, received)
        }
        return Sample(date: date, download: download * 8, upload: upload * 8)
    }
}
