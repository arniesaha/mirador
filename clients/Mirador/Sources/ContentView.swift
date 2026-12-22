import SwiftUI

struct ContentView: View {
    @StateObject private var profiles: ProfileStore
    @StateObject private var sessions = SessionSwitchCoordinator<RemoteSession>()
    @State private var activeProfileID: UUID?
    @State private var editor: ProfileEditorRequest?
    @State private var errorMessage: String?
    @State private var attemptedAutoConnect = false

    init(credentials: ProfileCredentialStoring? = nil) {
        // UI tests use an in-memory credential backend, so unsigned simulator runs never create or
        // inspect a real Keychain item. Normal launches always use the production Keychain store.
        let store: ProfileCredentialStoring
        if let credentials {
            store = credentials
        } else if ProcessInfo.processInfo.environment["MIRADOR_UI_TESTING"] == nil {
            store = KeychainProfileCredentials()
        } else {
            store = EphemeralProfileCredentials()
        }
        let environment = ProcessInfo.processInfo.environment
        let defaults: UserDefaults
        if environment["MIRADOR_UI_TESTING"] != nil,
           let suite = environment["MIRADOR_UI_TEST_DEFAULTS_SUITE"],
           let isolatedDefaults = UserDefaults(suiteName: suite) {
            defaults = isolatedDefaults
        } else {
            defaults = .standard
        }
        _profiles = StateObject(wrappedValue: ProfileStore(defaults: defaults, credentials: store))
    }

    var body: some View {
        Group {
            if let session = sessions.active {
                RemoteScreenView(session: session, profileName: activeProfileName) {
                    sessions.leaveActiveSession()
                    activeProfileID = nil
                }
            } else {
                hostPicker
            }
        }
        .onAppear(perform: maybeAutoConnect)
        .sheet(item: $editor) { request in
            ProfileEditor(profile: request.profile, token: request.token) { profile, token in
                do {
                    _ = try profiles.save(profile: profile, token: token)
                    editor = nil
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
        }
        .alert("Connection setup", isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var activeProfileName: String {
        profiles.profiles.first(where: { $0.id == activeProfileID })?.name ?? "Automation Mac"
    }

    private var hostPicker: some View {
        NavigationStack {
            List {
                if let migrationError = profiles.migrationError {
                    Section("Saved connection needs attention") {
                        Text(migrationError)
                            .font(.footnote)
                            .foregroundStyle(.orange)
                        Button("Try migration again", action: profiles.retryLegacyMigration)
                        if let legacy = profiles.legacyRecovery {
                            Button("Connect saved \(legacy.profile.name)") {
                                connect(profile: legacy.profile, token: legacy.token, activeID: nil)
                            }
                        }
                    }
                }

                if profiles.profiles.isEmpty {
                    ContentUnavailableView(
                        "No saved Macs",
                        systemImage: "desktopcomputer",
                        description: Text("Install the Mirador companion on your Mac, then tap + to add it here.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    Section("Saved Macs") {
                        ForEach(profiles.profiles) { profile in
                            Button {
                                profiles.select(profile.id)
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: profile.id == profiles.selectedID ? "checkmark.circle.fill" : "desktopcomputer")
                                        .foregroundStyle(profile.id == profiles.selectedID ? Color.accentColor : .secondary)
                                    VStack(alignment: .leading) {
                                        Text(profile.name)
                                        Text("\(profile.host):\(profile.port)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                }
                            }
                            .accessibilityIdentifier("profile-\(profile.id.uuidString)")
                            .contextMenu {
                                Button("Edit", systemImage: "pencil") { edit(profile) }
                                Button("Delete", systemImage: "trash", role: .destructive) { delete(profile) }
                            }
                        }
                        .onDelete(perform: deleteProfiles)
                    }

                    if let profile = profiles.selectedProfile {
                        Section {
                            Button {
                                connect(profile: profile)
                            } label: {
                                Label("Connect to \(profile.name)", systemImage: "play.display")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("connect-selected-mac")

                            Button("Edit \(profile.name)", systemImage: "pencil") { edit(profile) }
                            Button("Delete \(profile.name)", systemImage: "trash", role: .destructive) {
                                delete(profile)
                            }
                            .accessibilityIdentifier("delete-selected-mac")
                        } footer: {
                            Text("Only one Mac can be controlled at a time. Disconnect before choosing another.")
                        }
                    }
                }
                MacSetupGuide(identifier: "host-setup")
            }
            .navigationTitle("Mirador")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { editor = ProfileEditorRequest(profile: nil, token: "") } label: {
                        Label("Add Mac", systemImage: "plus")
                    }
                    .accessibilityIdentifier("add-mac")
                }
            }
        }
    }

    private func edit(_ profile: HostProfile) {
        do {
            editor = ProfileEditorRequest(profile: profile, token: try profiles.token(for: profile))
        } catch {
            errorMessage = "Could not read the token for \(profile.name). \(error.localizedDescription)"
        }
    }

    private func deleteProfiles(at offsets: IndexSet) {
        do {
            try profiles.delete(at: offsets)
        } catch {
            errorMessage = "Could not delete the selected Macs. \(error.localizedDescription)"
        }
    }

    private func delete(_ profile: HostProfile) {
        if activeProfileID == profile.id {
            sessions.leaveActiveSession()
            activeProfileID = nil
        }
        do {
            try profiles.delete(profile)
        } catch {
            errorMessage = "Could not delete \(profile.name). \(error.localizedDescription)"
        }
    }

    private func connect(profile: HostProfile) {
        do {
            try connect(profile: profile, token: profiles.token(for: profile), activeID: profile.id)
        } catch {
            errorMessage = "Could not connect to \(profile.name). \(error.localizedDescription)"
        }
    }

    private func connect(profile: HostProfile, token: String, activeID: UUID?) {
        guard profile.isValid else {
            errorMessage = "\(profile.name) has an invalid host or port. Edit this Mac and try again."
            return
        }
        // activate() stops any prior session before the new one is made visible.
        sessions.activate(RemoteSession(config: ServerConfig(host: profile.host, port: String(profile.port), token: token)))
        activeProfileID = activeID
    }

    /// Automation overrides remain ephemeral: environment values are used for this launch only and
    /// are never copied into a HostProfile or UserDefaults.
    private func maybeAutoConnect() {
        guard !attemptedAutoConnect, sessions.active == nil else { return }
        attemptedAutoConnect = true
        let environment = ProcessInfo.processInfo.environment
        let selected = profiles.selectedProfile
        do {
            guard let automation = try AutomationConnectionResolver.resolve(
                environment: environment,
                selectedProfile: selected,
                selectedToken: { try selected.map { try profiles.token(for: $0) } ?? "" }
            ) else { return }
            connect(profile: automation.profile, token: automation.token, activeID: nil)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct MacSetupGuide: View {
    let identifier: String
    #if DEBUG
    @State private var capturedURL: URL?
    #endif

    var body: some View {
        Section {
            Link("Set up your Mac", destination: URL(string: "https://arniesaha.github.io/mirador/setup.html")!)
                .accessibilityIdentifier(identifier)
                .accessibilityHint("Opens the setup guide in your browser.")
                #if DEBUG
                // Exercise the real link in UI tests without leaving the app or fetching the page.
                .transformEnvironment(\.openURL) { openURL in
                    if ProcessInfo.processInfo.environment["MIRADOR_UI_TESTING"] != nil {
                        openURL = OpenURLAction { url in
                            capturedURL = url
                            return .handled
                        }
                    }
                }
                .alert("External URL", isPresented: Binding(
                    get: { capturedURL != nil }, set: { if !$0 { capturedURL = nil } }
                )) {
                    Button("OK") { capturedURL = nil }
                } message: {
                    Text(verbatim: capturedURL?.absoluteString ?? "")
                }
                #endif
        } footer: {
            Text("Find your Mac’s address and token. Connect over a trusted local network or private VPN.")
        }
    }
}

private final class EphemeralProfileCredentials: ProfileCredentialStoring {
    private var tokens: [UUID: String] = [:]

    func token(for profileID: UUID) throws -> String? { tokens[profileID] }
    func save(token: String, for profileID: UUID) throws { tokens[profileID] = token }
    func removeToken(for profileID: UUID) throws { tokens.removeValue(forKey: profileID) }
}

private struct ProfileEditorRequest: Identifiable {
    let id: UUID
    let profile: HostProfile?
    let token: String

    init(profile: HostProfile?, token: String) {
        id = profile?.id ?? UUID()
        self.profile = profile
        self.token = token
    }
}

private struct ProfileEditor: View {
    @Environment(\.dismiss) private var dismiss
    let existingProfile: HostProfile?
    let save: (HostProfile, String) -> Void
    @State private var name: String
    @State private var host: String
    @State private var port: String
    @State private var token: String

    init(profile: HostProfile?, token: String, save: @escaping (HostProfile, String) -> Void) {
        existingProfile = profile
        self.save = save
        _name = State(initialValue: profile?.name ?? "")
        _host = State(initialValue: profile?.host ?? "")
        _port = State(initialValue: profile.map { String($0.port) } ?? "8787")
        _token = State(initialValue: token)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                    TextField("Host or IP", text: $host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("Port", text: $port)
                        .keyboardType(.numberPad)
                    SecureField("Token", text: $token)
                } header: {
                    Text("Mac")
                } footer: {
                    Text("Mirador stores the token in Keychain on this device.")
                }
                if existingProfile == nil {
                    MacSetupGuide(identifier: "add-mac-setup")
                }
            }
            .navigationTitle(existingProfile == nil ? "Add Mac" : "Edit Mac")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: dismiss.callAsFunction) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let portNumber = Int(port.trimmingCharacters(in: .whitespacesAndNewlines)) else { return }
                        save(HostProfile(id: existingProfile?.id ?? UUID(),
                                         name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                                         host: host.trimmingCharacters(in: .whitespacesAndNewlines),
                                         port: portNumber),
                             token.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                              !(1...65_535).contains(Int(port) ?? 0))
                }
            }
        }
    }
}
