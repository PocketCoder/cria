import CriaKit
import ServiceManagement
import SwiftUI

// The Settings topics only the Mac has, or shows differently. The rest are the iPhone's own sections.

/// Settings > General: startup, menu bar and Dock, and the sidebar.
struct MacGeneralSections: View {
    @Bindable var prefs: PreferencesModel
    @AppStorage(MacPrefs.menuBar) private var menuBar = true
    @AppStorage(MacPrefs.closeToMenuBar) private var closeToMenuBar = true
    @AppStorage(MacPrefs.hideDock) private var hideDock = false
    @AppStorage(MacPrefs.showFavourites) private var showFavourites = true
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    /// The places the main window can open on (read by `MacShellView` through `MacSelection(home:)`).
    private static let startTabs: [AppTab] = [.today, .upcoming, .inbox, .favorites, .search]

    var body: some View {
        Section("Startup") {
            Toggle("Open at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
            if let loginError { Text(loginError).foregroundStyle(Color(.destructive)).font(.system(size: 12)) }
            Picker("Start on", selection: $prefs.value.custom.homeView) {
                ForEach(Self.startTabs, id: \.self) { Text($0.title).tag($0) }
            }
            Toggle("Same start view on all devices", isOn: $prefs.value.custom.syncHomeView)
        }
        Section("Menu bar and Dock") {
            Toggle(isOn: $menuBar) {
                SettingRow("Show Cria in the menu bar", help: "Today\u{2019}s tasks and New Task, one click away.")
            }
            Toggle("Keep running when the window closes", isOn: $closeToMenuBar)
            Toggle("Hide Dock icon while the window is closed", isOn: $hideDock)
                .onChange(of: hideDock) { MacActivation.update() }
        }
        Section("Sidebar") {
            Toggle("Show task counts", isOn: $prefs.value.custom.showTaskCount)
            Toggle("Show favourite projects", isOn: $showFavourites)
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        // Already what the system has (this also runs after the toggle snaps back from a failure).
        guard enabled != (SMAppService.mainApp.status == .enabled) else { return }
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = ErrorMessage.text(for: error)
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

/// Settings > Account: who is signed in and where, the iPhone's account rows, and Sign out.
struct MacAccountSections: View {
    let services: AppServices
    let model: SettingsModel
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    @State private var confirmingSignOut = false

    private var displayName: String { model.general.name.isEmpty ? model.username : model.general.name }

    var body: some View {
        Section {
            HStack(spacing: 14) {
                AccountInitials(name: displayName)
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayName).font(.system(size: 15, weight: .semibold))
                    Text(URL(string: model.server)?.host() ?? model.server)
                        .font(.system(size: 12))
                        .foregroundStyle(MacTheme.label2)
                }
            }
            .padding(.vertical, 6)
            .accessibilityElement(children: .combine)
        }
        AccountSections(services: services, model: model)
        Section {
            Button("Sign out\u{2026}", role: .destructive) { confirmingSignOut = true }
                .confirmationDialog("Sign out of Cria?", isPresented: $confirmingSignOut) {
                    Button("Sign out", role: .destructive) { onSignOut(false) }
                }
        }
    }
}

/// Settings > Teams: the teams as rows of the pane, each opening in a sheet. The iPhone's `TeamsView` pushes instead.
struct MacTeamsSections: View {
    let services: AppServices
    @State private var teams: [Team] = []
    @State private var loaded = false
    @State private var errorMessage: String?
    @State private var newName = ""
    @State private var creating = false

    var body: some View {
        Section {
            ForEach(teams) { team in
                SettingsLinkRow(team.name) {
                    TeamDetailView(services: services, teamId: team.serverId, onChange: { Task { await load() } })
                }
            }
            if loaded && teams.isEmpty { Text("No teams yet.").foregroundStyle(MacTheme.label2) }
            Button("New team\u{2026}") { creating = true }
                .alert("New team", isPresented: $creating) {
                    TextField("Name", text: $newName)
                    Button("Create") { Task { await create() } }
                    Button("Cancel", role: .cancel) { newName = "" }
                }
        }
        .task { await load() }
        SettingsErrorSection(message: errorMessage)
    }

    private func load() async {
        do {
            teams = try await services.api.teams()
            loaded = true
            errorMessage = nil
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    private func create() async {
        let name = newName.trimmingCharacters(in: .whitespaces)
        newName = ""
        guard !name.isEmpty else { return }
        do {
            _ = try await services.api.createTeam(name: name)
            await load()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
