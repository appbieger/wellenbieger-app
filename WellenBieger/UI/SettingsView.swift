import SwiftUI

enum SettingsTab: Hashable {
    case general
    case connections
}

struct SettingsView: View {
    let session: AppSession

    @State private var tab: SettingsTab

    init(session: AppSession) {
        self.session = session
        var tab: SettingsTab = session.isDemo || !session.charts.isEmpty ? .general : .connections
        #if DEBUG
        tab = ScreenshotMode.settingsTab ?? tab
        #endif
        _tab = State(initialValue: tab)
    }

    var body: some View {
        TabView(selection: $tab) {
            GeneralSettings(session: session)
                .tabItem { Label("settings.general", systemImage: "gearshape") }
                .tag(SettingsTab.general)
            ConnectionsSettings(session: session)
                .tabItem { Label("settings.connections", systemImage: "network") }
                .tag(SettingsTab.connections)
        }
        .fixedSize()
    }
}

struct GeneralSettings: View {
    let session: AppSession

    @AppStorage(MenuBarStyle.key) private var style = MenuBarStyle.graph

    var body: some View {
        @Bindable var session = session
        Form {
            Picker("settings.menuBarStyle", selection: $style) {
                ForEach(MenuBarStyle.allCases, id: \.self) { Text($0.titleKey) }
            }
            Toggle(isOn: $session.isDemo) {
                Text("settings.demo")
                Text("settings.demo.help")
            }
            .accessibilityIdentifier("settings.demo")
        }
        .formStyle(.grouped)
        .scrollIndicators(.never)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The list of connections and the form of the selected one.
struct ConnectionsSettings: View {
    let session: AppSession

    @State private var selection: String?
    @State private var isRemoving = false

    init(session: AppSession, selection: String? = nil) {
        self.session = session
        var selection = selection ?? session.connections.first?.id
        #if DEBUG
        selection = ScreenshotMode.selectedConnection ?? selection
        #endif
        _selection = State(initialValue: selection)
    }

    private var selected: ConnectionController? {
        session.connections.first { $0.id == selection } ?? session.connections.first
    }

    var body: some View {
        Group {
            if session.isDemo {
                message("settings.connections.demo", symbol: "play.circle")
            } else {
                HStack(spacing: 0) {
                    sidebar.frame(width: 180)
                    Divider()
                    if let selected {
                        ConnectionForm(connection: selected)
                            .id(selected.id)
                    } else {
                        message(session.keychainFailed ? "settings.keychainFailed" : "settings.connections.none",
                            symbol: session.keychainFailed ? "key.slash" : "network")
                    }
                }
            }
        }
        .frame(width: 640, height: 560)
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            List(selection: Binding(get: { selected?.id }, set: { selection = $0 })) {
                ForEach(session.connections) { connection in
                    Label {
                        Text(verbatim: connection.settings.name)
                    } icon: {
                        Image(systemName: symbol(of: connection)).foregroundStyle(.secondary)
                    }
                    .tag(connection.id)
                }
                .onMove { session.move(from: $0, to: $1) }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            Divider()
            HStack {
                Menu {
                    ForEach(PluginKind.allCases) { plugin in
                        Button(plugin.name) { selection = session.add(plugin)?.id ?? selection }
                    }
                } label: {
                    Label("settings.add", systemImage: "plus")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityIdentifier("settings.add")
                Spacer()
                Button { isRemoving = true } label: {
                    Label("settings.remove", systemImage: "minus")
                        .labelStyle(.iconOnly)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(selected == nil)
                .help("settings.remove")
                .accessibilityIdentifier("settings.remove")
            }
            .padding(8)
            .confirmationDialog("settings.remove.question", isPresented: $isRemoving, presenting: selected) { connection in
                Button("settings.remove", role: .destructive) { session.remove(connection) }
            }
        }
    }

    private func symbol(of connection: ConnectionController) -> String {
        if connection.keychainFailed { return "key.slash" }
        guard let monitor = connection.monitor else { return "circle.dashed" }
        if connection.fingerprintToConfirm != nil { return "lock.trianglebadge.exclamationmark" }
        return monitor.connection.state.message?.symbol ?? "checkmark.circle"
    }

    private func message(_ text: LocalizedStringKey, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .foregroundStyle(.secondary)
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The name, the sign-in, and the bandwidth of one connection.
struct ConnectionForm: View {
    @Bindable var connection: ConnectionController

    @State private var values: [String: String] = [:]
    @State private var isInvalid = false

    var body: some View {
        Form {
            Section {
                TextField("settings.name", text: $connection.settings.name)
                LabeledContent("settings.plugin") { Text(verbatim: connection.settings.plugin.name) }
                Toggle("settings.isInMenuBar", isOn: $connection.settings.isInMenuBar)
            }
            signIn
            // The certificate comes first, and both together don't fit on a small screen.
            if connection.fingerprintToConfirm == nil { scale }
        }
        .formStyle(.grouped)
        .scrollIndicators(.never)
        .onAppear { values = connection.credentials?.values ?? [:] }
        .onChange(of: connection.credentials) { values = connection.credentials?.values ?? [:] }
    }

    private var signIn: some View {
        Section {
            ForEach(connection.settings.plugin.signInFields) { field in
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
            if let fingerprint = connection.fingerprintToConfirm {
                VStack(alignment: .leading, spacing: 8) {
                    Label("settings.certificate.title", systemImage: "lock.trianglebadge.exclamationmark")
                        .font(.headline)
                    Text("settings.certificate.help")
                    Text(verbatim: FingerprintText.lines(fingerprint))
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                    Button("settings.certificate.confirm") { connection.confirmCertificate(fingerprint) }
                }
            }
            HStack {
                Spacer()
                Button("settings.connect") {
                    isInvalid = !connection.connect(with: values) && !connection.keychainFailed
                }
                .keyboardShortcut(.defaultAction)
                // The monitor keeps retrying the stored values, so connecting again with them changes nothing.
                .disabled(values == connection.credentials?.values)
            }
        } header: {
            Text("settings.connection")
        } footer: {
            Text(connection.settings.plugin.help)
        }
    }

    private var scale: some View {
        Section {
            TextField("settings.scale.download", value: $connection.settings.downloadMegabits, format: .number)
            TextField("settings.scale.upload", value: $connection.settings.uploadMegabits, format: .number)
        } header: {
            Text("settings.scale")
        } footer: {
            Text("settings.scale.help")
        }
    }

    private var status: (text: LocalizedStringKey, symbol: String)? {
        if connection.keychainFailed { return ("settings.keychainFailed", "key.slash") }
        if isInvalid { return ("settings.invalid", "exclamationmark.triangle") }
        guard let monitor = connection.monitor, connection.fingerprintToConfirm == nil else { return nil }
        return switch monitor.connection.state {
        case .connected: ("state.connected", "checkmark.circle")
        case let state: state.message
        }
    }
}
