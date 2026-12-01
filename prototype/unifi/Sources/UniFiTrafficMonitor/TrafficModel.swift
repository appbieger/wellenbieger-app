import Foundation
import SwiftUI

struct TrafficSample: Identifiable {
    let id = UUID()
    let date: Date
    let downMbps: Double
    let upMbps: Double
}

@MainActor
final class TrafficModel: ObservableObject {
    /// Sichtbares Zeitfenster im Graph.
    static let window: TimeInterval = 20

    @Published private(set) var samples: [TrafficSample] = []
    @Published private(set) var status: String = "Nicht konfiguriert"
    @Published private(set) var isError = false
    /// Wie viele Abfragen einen neuen Wert geliefert haben – zeigt, wie oft die UDM aktualisiert.
    @Published private(set) var changedReadings = 0
    @Published private(set) var totalReadings = 0

    private static let defaults = UserDefaults.standard

    @Published var host: String = defaults.string(forKey: "host") ?? "192.168.1.1" {
        didSet { Self.defaults.set(host, forKey: "host") }
    }
    /// Prototyp: liegt in UserDefaults, gehört später in den Schlüsselbund.
    @Published var apiKey: String = defaults.string(forKey: "apiKey") ?? "" {
        didSet { Self.defaults.set(apiKey, forKey: "apiKey") }
    }
    @Published var interval: Double = (defaults.object(forKey: "interval") as? Double) ?? 1.0 {
        didSet { Self.defaults.set(interval, forKey: "interval") }
    }
    @Published var modeRaw: String = defaults.string(forKey: "mode") ?? MeasureMode.rateField.rawValue {
        didSet { Self.defaults.set(modeRaw, forKey: "mode") }
    }

    var mode: MeasureMode { MeasureMode(rawValue: modeRaw) ?? .rateField }

    private var task: Task<Void, Never>?
    private var lastCounter: RawReading?
    private var lastRate: (Double, Double)?

    init() {
        if !apiKey.isEmpty { start() }
    }

    var latest: TrafficSample? { samples.last }

    var menuBarLabel: String {
        guard let s = latest else { return "↓ –  ↑ –" }
        return "↓ \(Self.format(s.downMbps))  ↑ \(Self.format(s.upMbps))"
    }

    static func format(_ mbps: Double) -> String {
        mbps >= 100 ? String(format: "%.0f", mbps) : String(format: "%.1f", mbps)
    }

    func start() {
        stop()
        samples = []
        lastCounter = nil
        lastRate = nil
        changedReadings = 0
        totalReadings = 0
        guard !apiKey.isEmpty else {
            status = "API-Key fehlt"
            isError = true
            return
        }
        let client = UniFiClient(host: host, apiKey: apiKey)
        let mode = self.mode
        let interval = max(0.5, self.interval)
        status = "Verbinde …"
        isError = false

        task = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let reading = try await client.fetch(mode: mode)
                    self?.ingest(reading)
                } catch {
                    self?.status = error.localizedDescription
                    self?.isError = true
                }
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func ingest(_ reading: RawReading) {
        totalReadings += 1
        var down = 0.0, up = 0.0

        switch reading.kind {
        case let .rate(rx, tx):
            if lastRate.map({ $0 != (rx, tx) }) ?? true { changedReadings += 1 }
            lastRate = (rx, tx)
            down = rx * 8 / 1_000_000
            up = tx * 8 / 1_000_000

        case let .counter(rx, tx):
            defer { lastCounter = reading }
            guard let prev = lastCounter, case let .counter(prx, ptx) = prev.kind else {
                status = "Erster Zählerwert, warte …"
                return
            }
            let dt = reading.date.timeIntervalSince(prev.date)
            guard dt > 0, rx >= prx, tx >= ptx else { return }   // Zähler-Reset ignorieren
            if rx != prx || tx != ptx { changedReadings += 1 }
            down = (rx - prx) * 8 / 1_000_000 / dt
            up = (tx - ptx) * 8 / 1_000_000 / dt
        }

        samples.append(TrafficSample(date: reading.date, downMbps: down, upMbps: up))
        let cutoff = Date().addingTimeInterval(-Self.window)
        samples.removeAll { $0.date < cutoff }
        status = "Live · \(mode == .rateField ? "Rate-Feld" : "Zähler-Differenz")"
        isError = false
    }
}
