import SwiftUI

struct SettingsView: View {
    let session: AppSession

    @AppStorage(MenuBarStyle.key) private var style = MenuBarStyle.graph
    @State private var values: [String: String] = [:]
    @State private var isInvalid = false
    @State private var isRemoving = false

    var body: some View {
        @Bindable var session = session
        Form {
            Section("settings.general") {
                Picker("settings.menuBarStyle", selection: $style) {
                    ForEach(MenuBarStyle.allCases, id: \.self) { Text($0.titleKey) }
                }
                Toggle(isOn: $session.isDemo) {
                    Text("settings.demo")
                    Text("settings.demo.help")
                }
                .accessibilityIdentifier("settings.demo")
            }
            if !session.isDemo {
                connection
                // The certificate comes first, and both together don't fit on a small screen.
                if session.fingerprintToConfirm == nil { scale(session.settings) }
            }
        }
        .formStyle(.grouped)
        .scrollIndicators(.never)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { values = session.credentials?.values ?? [:] }
        .onChange(of: session.plugin) {
            values = session.credentials?.values ?? [:]
            isInvalid = false
        }
        .onChange(of: session.credentials) { values = session.credentials?.values ?? [:] }
    }

    @ViewBuilder
    private var connection: some View {
        Section {
            Picker("settings.plugin", selection: Bindable(session).plugin) {
                ForEach(PluginKind.allCases) { Text(verbatim: $0.name).tag($0) }
            }
            .accessibilityIdentifier("settings.plugin")
            ForEach(session.plugin.signInFields) { field in
                let value = Binding(get: { values[field.id, default: ""] }, set: { values[field.id] = $0 })
                if field.isSecret {
                    SecureField(text: value) { Text(field.label) }
                } else {
                    TextField(text: value) { Text(field.label) }
                }
            }
            if let status {
                Label(status.text, systemImage: status.symbol)
                    .foregroundStyle(.secondary)
            }
            if let fingerprint = session.fingerprintToConfirm {
                VStack(alignment: .leading, spacing: 8) {
                    Label("settings.certificate.title", systemImage: "lock.trianglebadge.exclamationmark")
                        .font(.headline)
                    Text("settings.certificate.help")
                    Text(verbatim: FingerprintText.lines(fingerprint))
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                    Button("settings.certificate.confirm") { session.confirmCertificate(fingerprint) }
                }
            }
            HStack {
                if session.credentials != nil {
                    Button("settings.remove", role: .destructive) { isRemoving = true }
                }
                Spacer()
                Button("settings.connect") { isInvalid = !session.connect(with: values) && !session.keychainFailed }
                    .keyboardShortcut(.defaultAction)
                    // The monitor keeps retrying the stored values, so connecting again with them changes nothing.
                    .disabled(values == session.credentials?.values)
            }
        } header: {
            Text("settings.connection")
        } footer: {
            Text(session.plugin.help)
        }
        .confirmationDialog("settings.remove.question", isPresented: $isRemoving) {
            Button("settings.remove", role: .destructive) { session.removeConnection() }
        }
    }

    private func scale(_ settings: AppSettings) -> some View {
        @Bindable var settings = settings
        return Section {
            TextField("settings.scale.download", value: $settings.downloadMegabits, format: .number)
            TextField("settings.scale.upload", value: $settings.uploadMegabits, format: .number)
        } header: {
            Text("settings.scale")
        } footer: {
            Text("settings.scale.help")
        }
        .onChange(of: settings.downloadMegabits) { session.applyScale() }
        .onChange(of: settings.uploadMegabits) { session.applyScale() }
    }

    private var status: (text: LocalizedStringKey, symbol: String)? {
        if session.keychainFailed { return ("settings.keychainFailed", "key.slash") }
        if isInvalid { return ("settings.invalid", "exclamationmark.triangle") }
        guard let monitor = session.monitor, session.fingerprintToConfirm == nil else { return nil }
        return switch monitor.connection.state {
        case .connected: ("state.connected", "checkmark.circle")
        case let state: state.message
        }
    }
}
