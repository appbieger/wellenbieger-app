import SwiftUI
import Charts

struct ContentView: View {
    @EnvironmentObject var model: TrafficModel
    @State private var showSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if showSettings || model.apiKey.isEmpty {
                SettingsView(onSave: {
                    model.start()
                    showSettings = false
                })
            } else {
                TrafficChart(samples: model.samples)
                    .frame(height: 160)
                footer
            }
        }
        .padding(16)
        .frame(width: 380)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Internet-Traffic").font(.headline)
                Text(model.status)
                    .font(.caption)
                    .foregroundStyle(model.isError ? .red : .secondary)
            }
            Spacer()
            Button {
                showSettings.toggle()
            } label: {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Image(systemName: "power")
            }
            .buttonStyle(.borderless)
        }
    }

    private var footer: some View {
        HStack(spacing: 24) {
            stat("Download", model.latest?.downMbps, .blue, "arrow.down")
            stat("Upload", model.latest?.upMbps, .orange, "arrow.up")
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Neue Werte").font(.caption2).foregroundStyle(.secondary)
                Text("\(model.changedReadings)/\(model.totalReadings)")
                    .font(.caption).monospacedDigit()
            }
            .help("Wie viele Abfragen einen geänderten Wert geliefert haben. Liegt das deutlich unter der Gesamtzahl, aktualisiert die UDM seltener als einmal pro Sekunde.")
        }
    }

    private func stat(_ title: String, _ value: Double?, _ color: Color, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: icon).font(.caption).foregroundStyle(color)
            Text(value.map { "\(TrafficModel.format($0)) Mbit/s" } ?? "–")
                .font(.title3.weight(.semibold))
                .monospacedDigit()
        }
    }
}

struct TrafficChart: View {
    let samples: [TrafficSample]

    var body: some View {
        let now = Date()
        Chart {
            ForEach(samples) { s in
                AreaMark(x: .value("Zeit", s.date), y: .value("Mbit/s", s.downMbps),
                         series: .value("Richtung", "Download"))
                    .foregroundStyle(.blue.opacity(0.15))
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Zeit", s.date), y: .value("Mbit/s", s.downMbps),
                         series: .value("Richtung", "Download"))
                    .foregroundStyle(.blue)
                    .interpolationMethod(.monotone)
                LineMark(x: .value("Zeit", s.date), y: .value("Mbit/s", s.upMbps),
                         series: .value("Richtung", "Upload"))
                    .foregroundStyle(.orange)
                    .interpolationMethod(.monotone)
            }
        }
        .chartXScale(domain: now.addingTimeInterval(-TrafficModel.window)...now)
        .chartXAxis {
            AxisMarks(values: .stride(by: .second, count: 5)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let d = value.as(Date.self) {
                        Text("-\(Int(now.timeIntervalSince(d).rounded())) s")
                    }
                }
            }
        }
        .chartYAxisLabel("Mbit/s")
        .animation(.linear(duration: 0.3), value: samples.count)
        .overlay {
            if samples.isEmpty {
                Text("Warte auf Daten …").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var model: TrafficModel
    var onSave: () -> Void

    var body: some View {
        Form {
            TextField("Host", text: $model.host, prompt: Text("192.168.1.1"))
            SecureField("API-Key", text: $model.apiKey)
            Picker("Messung", selection: $model.modeRaw) {
                ForEach(MeasureMode.allCases) { m in
                    Text(m.label).tag(m.rawValue)
                }
            }
            Stepper("Intervall: \(model.interval, specifier: "%.1f") s",
                    value: $model.interval, in: 0.5...5, step: 0.5)
            HStack {
                Spacer()
                Button("Speichern und starten", action: onSave)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .formStyle(.grouped)
        .frame(height: 260)
    }
}
