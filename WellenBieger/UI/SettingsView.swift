import ServiceManagement
import SwiftUI

enum SettingsTab: Hashable {
    case general
    case connections
    case about
}

/// Every tab has this width, so the window keeps it and only its height changes, as in Apple's settings windows.
private let settingsWidth: CGFloat = 500

struct SettingsView: View {
    let session: AppSession

    @State private var tab: SettingsTab

    init(session: AppSession) {
        self.session = session
        var tab: SettingsTab = session.charts.isEmpty || session.connectionToEdit != nil || session.pluginToAdd != nil
            ? .connections : .general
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
            AboutSettings()
                .tabItem { Label("settings.about", systemImage: "info.circle") }
                .tag(SettingsTab.about)
        }
        .fixedSize()
        .onChange(of: session.connectionToEdit) { if $1 != nil { tab = .connections } }
        // The window keeps its tab after it's closed.
        .onChange(of: session.pluginToAdd, initial: true) { if $1 != nil { tab = .connections } }
    }
}

struct GeneralSettings: View {
    let session: AppSession
    /// Else only a right-click leads to Quit, which not everybody finds.
    var quit: () -> Void = { NSApplication.shared.terminate(nil) }

    @AppStorage(MenuBarStyle.key) private var style = MenuBarStyle.graph
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled
    /// macOS waits for the user to allow it in System Settings.
    @State private var needsApproval = SMAppService.mainApp.status == .requiresApproval
    @State private var isResetting = false
    @State private var resetFailed = false

    var body: some View {
        Form {
            Section {
                Toggle("settings.launchAtLogin", isOn: $launchesAtLogin)
                    .frame(height: 22)
                    .onChange(of: launchesAtLogin) {
                        // The app moves the switch back itself while macOS waits for the user's permission.
                        if $1 != (SMAppService.mainApp.status == .enabled) { setLaunchAtLogin($1) }
                    }
                if needsApproval {
                    HStack {
                        WarningLabel("settings.launchAtLogin.approval")
                        Spacer()
                        Button("settings.launchAtLogin.open") { SMAppService.openSystemSettingsLoginItems() }
                            .controlSize(.small)
                    }
                }
                Picker("settings.menuBarStyle", selection: $style) {
                    ForEach(MenuBarStyle.allCases, id: \.self) { Text($0.titleKey) }
                }
                .accessibilityIdentifier("settings.menuBarStyle")
            } footer: {
                // Rarely needed, so small and out of the way, like Restore Defaults in System Settings.
                VStack(alignment: .leading, spacing: 8) {
                    if resetFailed { WarningLabel("settings.keychainFailed") }
                    HStack {
                        Button("settings.quit", action: quit)
                            .accessibilityIdentifier("settings.quit")
                        Spacer()
                        Button("settings.reset") { isResetting = true }
                            .accessibilityIdentifier("settings.reset")
                    }
                    .controlSize(.small)
                }
                .padding(.top, 8)
            }
        }
        .confirmationDialog("settings.reset.question", isPresented: $isResetting) {
            Button("settings.reset.confirm", role: .destructive) {
                style = .graph
                setLaunchAtLogin(false)
                resetFailed = !session.reset()
            }
        } message: {
            Text("settings.reset.message")
        }
        .formStyle(.grouped)
        .scrollIndicators(.never)
        .frame(width: settingsWidth)
        .fixedSize(horizontal: false, vertical: true)
        // The user may have changed it in System Settings meanwhile.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            readLaunchAtLogin()
        }
    }

    /// macOS asks the user to allow it in System Settings, so the switch follows what it actually did.
    private func setLaunchAtLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {}
        readLaunchAtLogin()
    }

    private func readLaunchAtLogin() {
        let status = SMAppService.mainApp.status
        needsApproval = status == .requiresApproval
        if (status == .enabled) != launchesAtLogin { launchesAtLogin = status == .enabled }
    }
}

/// The app's name, version, and links, with feedback among them.
struct AboutSettings: View {
    /// Read from the bundle, because macOS hands this app the generic icon, through `NSApp` and `NSWorkspace` alike.
    private static let icon: NSImage = {
        guard let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
            let image = NSImage(contentsOf: url)
        else { return NSApp.applicationIconImage }
        return image
    }()

    /// Fixed in snapshots, so a new version doesn't change them.
    var version = Self.bundleVersion

    private static var bundleVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "\(short) (\(build))"
    }

    var body: some View {
        Form {
            Section {
                VStack(spacing: 6) {
                    Image(nsImage: Self.icon)
                        .resizable()
                        .frame(width: 64, height: 64)
                    Text(verbatim: "WellenBieger").font(.headline)
                    Text("settings.about.version \(version)")
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }
            Section {
                link("settings.about.website", url: "settings.about.website.url")
                link("settings.about.guide", url: "settings.about.guide.url")
                Button { NSWorkspace.shared.open(Feedback.url()) } label: { row("menu.feedback") }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.feedback")
                link("settings.about.privacy", url: "settings.about.privacy.url")
            } footer: {
                Text(verbatim: "© 2026 Stephan Tomforde")
                    .frame(maxWidth: .infinity)
            }
        }
        .formStyle(.grouped)
        .scrollIndicators(.never)
        .frame(width: settingsWidth)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The addresses are translated, because the website and the guide exist in German and English.
    private func link(_ title: LocalizedStringKey, url: String.LocalizationValue) -> some View {
        Link(destination: URL(string: String(localized: url))!) { row(title) }
            .buttonStyle(.plain)
    }

    /// The whole row reacts to a click, as in System Settings.
    private func row(_ title: LocalizedStringKey) -> some View {
        LabeledContent(title) { Image(systemName: "arrow.up.forward").foregroundStyle(.secondary) }
            .contentShape(.rect)
    }
}

/// The connections as a list like the VPN pane of System Settings. The info button opens one connection in a sheet.
struct ConnectionsSettings: View {
    let session: AppSession

    @State private var editing: ConnectionController?
    /// Whether the sheet opens with the manual bandwidth, because the popover asked for it.
    @State private var editsScale = false
    /// The connection that was just added, which Cancel removes again.
    @State private var newID: String?

    init(session: AppSession, editing: String? = nil) {
        self.session = session
        var editing = editing
        #if DEBUG
        editing = ScreenshotMode.selectedConnection ?? editing
        #endif
        _editing = State(initialValue: session.connections.first { $0.id == editing })
    }

    var body: some View {
        Form {
            Section {
                if session.connections.isEmpty { empty }
                ForEach(session.connections) { connection in
                    HStack {
                        ConnectionRow(connection: connection)
                        Spacer()
                        Toggle("settings.isInMenuBar", isOn: Binding(
                            get: { connection.settings.isInMenuBar }, set: { connection.settings.isInMenuBar = $0 }))
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .help("settings.isInMenuBar")
                            .accessibilityLabel(Text(verbatim: connection.settings.name) + Text(verbatim: ", ") + Text("settings.isInMenuBar"))
                        Button { open(connection) } label: {
                            Label("settings.details", systemImage: "info.circle")
                                .labelStyle(.iconOnly)
                                .font(.title3)
                        }
                        .buttonStyle(.borderless)
                        .help("settings.details")
                        .accessibilityLabel(Text(verbatim: connection.settings.name) + Text(verbatim: ", ") + Text("settings.details"))
                    }
                    .contextMenu {
                        Button("settings.moveUp") { move(connection, by: -1) }
                            .disabled(connection.id == session.connections.first?.id)
                        Button("settings.moveDown") { move(connection, by: 1) }
                            .disabled(connection.id == session.connections.last?.id)
                    }
                }
                .onMove { session.move(from: $0, to: $1) }
            } footer: {
                HStack {
                    if session.connections.count > 1 {
                        Text("settings.connections.order").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Menu {
                        ForEach(PluginKind.allCases) { plugin in
                            // A plugin with a sign-in opens a sheet, the demo starts at once.
                            Button(plugin.needsSignIn ? String(localized: "settings.add.plugin \(plugin.name)") : plugin.name) {
                                add(plugin)
                            }
                        }
                    } label: {
                        Label("settings.add", systemImage: "plus")
                    }
                    .fixedSize()
                    .accessibilityIdentifier("settings.add")
                }
            }
        }
        .formStyle(.grouped)
        .scrollIndicators(.never)
        .frame(width: settingsWidth)
        .fixedSize(horizontal: false, vertical: true)
        .sheet(item: $editing, onDismiss: { newID = nil }) { connection in
            ConnectionSheet(connection: connection, editsScale: editsScale, isNew: connection.id == newID) {
                session.remove(connection)
            }
        }
        .onAppear(perform: openRequested)
        .onChange(of: session.connectionToEdit) { openRequested() }
        .onChange(of: session.pluginToAdd) { openRequested() }
    }

    @ViewBuilder
    private var empty: some View {
        if session.keychainFailed {
            VStack(alignment: .leading, spacing: 8) {
                WarningLabel("settings.keychainFailed")
                Button("settings.retry") { session.start() }
            }
        } else {
            ContentUnavailableView {
                Label("settings.connections.empty", systemImage: "wifi.router")
            } description: {
                Text("settings.connections.none")
            }
        }
    }

    private func open(_ connection: ConnectionController, editsScale: Bool = false) {
        self.editsScale = editsScale
        editing = connection
    }

    private func add(_ plugin: PluginKind) {
        guard let connection = session.add(plugin) else { return }
        if plugin.needsSignIn {
            newID = connection.id
            open(connection)
        }
    }

    private func move(_ connection: ConnectionController, by offset: Int) {
        guard let index = session.connections.firstIndex(where: { $0.id == connection.id }) else { return }
        session.move(from: [index], to: offset < 0 ? index - 1 : index + 2)
    }

    private func openRequested() {
        if let plugin = session.pluginToAdd {
            session.pluginToAdd = nil
            // A sheet that is still open comes first.
            if editing == nil { add(plugin) }
        }
        guard let request = session.connectionToEdit else { return }
        session.connectionToEdit = nil
        if let connection = session.connections.first(where: { $0.id == request.id }) {
            open(connection, editsScale: request.editsScale)
        }
    }
}

/// What the user types into the sign-in fields until they confirm it with OK.
@MainActor
@Observable
final class SignInDraft {
    var values: [String: String] = [:]
    var isInvalid = false
}

/// One connection. OK is the only place that commits: it connects with changed sign-in values. Cancel undoes the rest,
/// and removes a connection that was just added.
struct ConnectionSheet: View {
    let connection: ConnectionController
    let editsScale: Bool
    let isNew: Bool
    /// The room below the top of the sheet. `nil` until the sheet is on a screen.
    @State var room: CGFloat?
    let remove: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft = SignInDraft()
    @State private var original: ConnectionSettings?
    /// OK connects before the device answers, so Cancel may have to undo it.
    @State private var originalCredentials: Credentials?
    @State private var isRemoving = false
    /// OK or a confirmed certificate connected, and the sheet waits for the device's answer.
    @State private var isConnecting = false

    var body: some View {
        // As high as its content, which grows with a hint. On a small screen, the form scrolls and the buttons stay visible.
        CappedHeight(maximum: max(room ?? .infinity, 240)) { content }
            .frame(width: 480)
            .background(SheetRoom { room = $0 })
    }

    private var content: some View {
        VStack(spacing: 0) {
            ConnectionForm(
                connection: connection, draft: draft, isNew: isNew, isScrollable: room != nil,
                didTrust: { isConnecting = !connection.keychainFailed })
            Divider()
            HStack {
                if !isNew {
                    Button("settings.remove.button") { isRemoving = true }
                        .accessibilityIdentifier("settings.remove")
                }
                Spacer()
                if isConnecting { ProgressView().controlSize(.small) }
                Button("settings.cancel", action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button(isNew ? "settings.add.confirm" : "settings.ok", action: confirm)
                    .keyboardShortcut(.defaultAction)
                    .disabled(isMissingValues || isConnecting)
                    .accessibilityIdentifier("settings.ok")
            }
            .padding()
        }
        .onAppear {
            original = connection.settings
            originalCredentials = connection.credentials
            // Shows the fields at once. Cancel turns the automatic bandwidth back on.
            if editsScale { connection.settings.isScaleManual = true }
        }
        .onChange(of: answer) { _, answer in
            guard isConnecting, let answer else { return }
            isConnecting = false
            if answer == .connected { dismiss() }
        }
        .confirmationDialog("settings.remove.question", isPresented: $isRemoving) {
            Button("settings.remove", role: .destructive) {
                dismiss()
                remove()
            }
        }
    }

    private enum Answer { case connected, needsAttention }

    /// How the device answered after OK, or `nil` while it hasn't.
    private var answer: Answer? {
        if connection.fingerprintToConfirm != nil || connection.keychainFailed { return .needsAttention }
        return switch connection.monitor?.connection.state {
        case .connected: .connected
        case .unreachable, .unauthorized: .needsAttention
        case nil: nil
        }
    }

    private var isMissingValues: Bool {
        connection.settings.plugin.signInFields.contains { draft.values[$0.id, default: ""].isEmpty }
    }

    private func confirm() {
        let stored = connection.credentials?.values ?? [:]
        guard connection.settings.plugin.needsSignIn, draft.values != stored else { return dismiss() }
        draft.isInvalid = !connection.connect(with: draft.values) && !connection.keychainFailed
        // The sheet stays open to show the certificate or what went wrong.
        if !draft.isInvalid, !connection.keychainFailed { isConnecting = true }
    }

    private func cancel() {
        if isNew {
            remove()
        } else if let original {
            connection.settings = original
            _ = connection.restore(originalCredentials)
        }
        dismiss()
    }
}

/// A generic symbol on a tile, in place of the maker's logo.
private struct DeviceIcon: View {
    let plugin: PluginKind
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: plugin.symbol)
            .font(.system(size: size / 2))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(plugin.tint.gradient, in: .rect(cornerRadius: size / 4))
    }
}

/// A colored dot and a word for the state of a connection, the same in the list and in the sheet.
private struct ConnectionStatus: View {
    let connection: ConnectionController

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(status.color).frame(width: 7, height: 7)
            Text(status.text).lineLimit(1)
        }
        .foregroundStyle(.secondary)
    }

    private var status: (text: LocalizedStringKey, color: Color) {
        if connection.keychainFailed { return ("state.keychainFailed", .red) }
        guard let monitor = connection.monitor else { return ("state.notSignedIn", .gray) }
        if connection.fingerprintToConfirm != nil { return ("settings.certificate.title", .orange) }
        return switch monitor.connection.state {
        case .connected: monitor.isStale ? ("state.stale", .orange) : ("state.connected", .green)
        case nil: ("state.connecting", .orange)
        case .unreachable: ("state.unreachable", .red)
        case .unauthorized: ("state.unauthorized", .red)
        }
    }
}

/// The device's symbol, its name, and its state, like the VPN list in System Settings.
private struct ConnectionRow: View {
    let connection: ConnectionController

    var body: some View {
        HStack(spacing: 8) {
            DeviceIcon(plugin: connection.settings.plugin)
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: connection.settings.name).lineLimit(1)
                ConnectionStatus(connection: connection).font(.caption)
            }
        }
        .padding(.vertical, 2)
    }
}

/// A problem the user has to act on, in warning colors instead of the gray of a hint.
private struct WarningLabel: View {
    let text: Text

    init(_ text: LocalizedStringKey) { self.text = Text(text) }
    init(_ text: Text) { self.text = text }

    var body: some View {
        Label {
            text.fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.yellow)
        }
    }
}

/// The name, the sign-in, and the bandwidth of one connection.
struct ConnectionForm: View {
    @Bindable var connection: ConnectionController
    var draft = SignInDraft()
    /// Leaves out what a new connection doesn't need yet. Otherwise its buttons lie behind the Dock on a small screen.
    var isNew = false
    /// Whether it may be higher than its place, so a scroll bar has to say so.
    var isScrollable = false
    /// The user confirmed the certificate, and the app connects again.
    var didTrust: () -> Void = {}

    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                HStack(spacing: 10) {
                    DeviceIcon(plugin: connection.settings.plugin, size: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: connection.settings.name)
                        ConnectionStatus(connection: connection).font(.callout)
                    }
                    if let values = connection.credentials?.values,
                        let url = connection.settings.plugin.webInterface(values)
                    {
                        Spacer()
                        Button("settings.webInterface") { openURL(url) }
                            .controlSize(.small)
                            .help(url.absoluteString)
                    }
                }
            }
            if !isNew { appearance }
            if connection.settings.plugin.needsSignIn {
                signIn
            } else {
                Section {} footer: { Text(connection.settings.plugin.help) }
            }
            // The certificate comes first, and both together don't fit on a small screen.
            if connection.fingerprintToConfirm == nil { scale }
        }
        .formStyle(.grouped)
        .scrollIndicators(isScrollable ? .automatic : .never)
        .onAppear(perform: fill)
        .onChange(of: connection.credentials) { fill() }
    }

    /// The stored values, or the defaults of a new connection.
    private func fill() {
        if let values = connection.credentials?.values {
            draft.values = values
        } else {
            for field in connection.settings.plugin.signInFields {
                if let value = field.defaultValue, draft.values[field.id] == nil { draft.values[field.id] = value }
            }
        }
    }

    /// How the popover and the menu bar show the connection.
    private var appearance: some View {
        Section {
            TextField("settings.name", text: $connection.settings.name)
            TextField(
                text: Binding(
                    get: { connection.settings.shortLabel ?? "" },
                    set: { connection.settings.shortLabel = String($0.prefix(ConnectionSettings.shortLabelLength)) }),
                prompt: Text("settings.shortLabel.prompt")
            ) { Text("settings.shortLabel") }
            Toggle("settings.isInMenuBar", isOn: $connection.settings.isInMenuBar)
                // A switch is a point lower on a 1x display, which would change the height of every snapshot.
                .frame(height: 22)
        }
    }

    private var signIn: some View {
        Section {
            ForEach(connection.settings.plugin.signInFields) { field in
                let value = Binding(get: { draft.values[field.id, default: ""] }, set: { draft.values[field.id] = $0 })
                let prompt = field.prompt.map { Text($0) }
                if field.isSecret {
                    SecureField(text: value, prompt: prompt) { Text(field.label) }
                } else {
                    TextField(text: value, prompt: prompt) { Text(field.label) }
                }
            }
            if connection.keychainFailed {
                WarningLabel("settings.keychainFailed")
            } else if draft.isInvalid {
                WarningLabel(connection.settings.plugin.invalidHelp)
            } else if let error = connection.monitor?.error, let help = connection.settings.plugin.help(for: error) {
                WarningLabel(Text(help))
            }
            if let fingerprint = connection.fingerprintToConfirm {
                VStack(alignment: .leading, spacing: 8) {
                    Label {
                        Text("settings.certificate.title")
                    } icon: {
                        Image(systemName: "lock.trianglebadge.exclamationmark").foregroundStyle(.orange)
                    }
                    .font(.headline)
                    Text(connection.hasChangedCertificate ? "settings.certificate.changed" : "settings.certificate.help")
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.secondary)
                    Text(verbatim: FingerprintText.lines(fingerprint))
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        // A cut fingerprint can't be compared.
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.fill.quaternary, in: RoundedRectangle(cornerRadius: 6))
                    Button("settings.certificate.confirm") {
                        connection.confirmCertificate(fingerprint)
                        didTrust()
                    }
                }
            }
        } header: {
            Text("settings.connection")
        } footer: {
            Text(connection.settings.plugin.help)
        }
    }

    private var scale: some View {
        Section {
            Toggle("settings.scale.automatic", isOn: Binding(
                get: { !connection.settings.isScaleManual }, set: { connection.settings.isScaleManual = !$0 }))
                .frame(height: 22)
            if connection.settings.isScaleManual {
                megabits("settings.scale.download", value: $connection.settings.downloadMegabits)
                megabits("settings.scale.upload", value: $connection.settings.uploadMegabits)
            }
        } header: {
            Text("settings.scale")
        } footer: {
            Text(connection.settings.isScaleManual ? "settings.scale.help" : "settings.scale.automatic.help")
        }
    }

    /// The unit stands next to the value, not in the label.
    private func megabits(_ title: LocalizedStringKey, value: Binding<Double?>) -> some View {
        LabeledContent(title) {
            HStack(spacing: 4) {
                TextField(title, value: value, format: .number)
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                Text("traffic.unit").foregroundStyle(.secondary)
            }
        }
    }
}
