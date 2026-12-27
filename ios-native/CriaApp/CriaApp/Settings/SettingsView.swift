import CriaKit
import SwiftUI

/// Settings sheet: account card, then General, Appearance, Notifications, Photo capture and Account sections, storage,
/// about, and sign out. The long sections live in their own files.
struct SettingsView: View {
    let services: AppServices
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    @State private var model: SettingsModel
    @State private var prefs: PreferencesModel
    @State private var projects: [ProjectRecord] = []
    @State private var fullSyncing = false
    /// A link-share session has no account: the account screens and server-backed preferences would only fail.
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false
    @Environment(\.dismiss) private var dismiss

    init(services: AppServices, onSignOut: @escaping (_ wipeLocalData: Bool) -> Void) {
        self.services = services
        self.onSignOut = onSignOut
        _model = State(initialValue: SettingsModel(services: services))
        _prefs = State(initialValue: PreferencesModel(services: services))
    }

    var body: some View {
        platformBody.onAppear { prefs.followServerChanges() }
    }

    @ViewBuilder private var platformBody: some View {
        #if os(macOS)
        macTabs
        #else
        phoneBody
        #endif
    }

    private var phoneBody: some View {
        NavigationStack {
            Form {
                if isLinkShare {
                    linkShareNotice
                } else {
                    accountCard
                }
                loadStatus
                GeneralSettingsSection(model: model, prefs: prefs, projects: projects, serverEditable: !isLinkShare)
                AppearanceSettingsSection(prefs: prefs)
                CustomiseSettingsSection(prefs: prefs)
                NotificationSettingsSection(services: services, model: model, onClose: { dismiss() }, prefs: prefs)
                PhotoCaptureSettingsSection(prefs: prefs, projects: projects)
                if !isLinkShare { accountSection }
                syncSection
                storageSection
                aboutSection
                if let message = model.errorMessage {
                    Section { Text(message).foregroundStyle(Color(.destructive)) }
                }
                SignOutSettingsSection(services: services, version: Self.version, onSignOut: onSignOut)
            }
            .criaSurface()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }.modifier(CriaProminentToolbarButton())
                }
            }
            .task { projects = ProjectTree.visible((try? services.store.projects()) ?? []) }
            // Once, not on every pop from a pushed screen: a reload then could race an in-flight save and revert it.
            // The model is shared with the Account screen, so the card shows a saved name without a re-read.
            .task { await model.loadIfNeeded() }
            .refreshable { await model.load() }
        }
    }

    private var displayName: String {
        model.general.name.isEmpty ? model.username : model.general.name
    }

    private var initials: String {
        let letters = displayName.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    private var accountCard: some View {
        Section {
            NavigationLink {
                AccountSettingsView(services: services, model: model)
            } label: {
                HStack(spacing: 14) {
                    Text(initials)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color(.primary))
                        .frame(width: 48, height: 48)
                        .background(Color(.primarySoft), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(displayName).font(Theme.rowTitle)
                        Text("@\(model.username)").font(Theme.rowSubtitle).foregroundStyle(Color(.mutedForeground))
                    }
                }
                .frame(minHeight: 72)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var accountSection: some View {
        Section("Account") {
            NavigationLink { ApiTokensView(services: services) } label: {
                SettingsLabel("API tokens", symbol: "key", token: .fleece500)
            }
            NavigationLink { McpConnectView(services: services) } label: {
                SettingsLabel("AI assistants (MCP)", symbol: "sparkles", token: .llama500)
            }
            NavigationLink { BotUsersView(services: services) } label: {
                SettingsLabel("Bots", symbol: "gearshape.2", token: .sky700)
            }
            NavigationLink { CaldavTokensView(services: services, username: model.username) } label: {
                SettingsLabel("CalDAV", symbol: "calendar.badge.plus", token: .meadow500)
            }
            NavigationLink { TeamsView(services: services) } label: {
                SettingsLabel("Teams", symbol: "person.2", token: .sky700)
            }
            NavigationLink { SecuritySettingsView(services: services, onSignOut: onSignOut) } label: {
                SettingsLabel("Security", symbol: "lock.shield", token: .coral500)
            }
            NavigationLink { SessionsView(services: services, onSignOut: onSignOut) } label: {
                SettingsLabel("Sessions", symbol: "iphone.and.arrow.forward", token: .llama500)
            }
            NavigationLink { DataSettingsView(services: services) } label: {
                SettingsLabel("Data", symbol: "externaldrive", token: .fleece500)
            }
        }
    }

    private var linkShareNotice: some View {
        Section {
            Label("Signed in with a share link", systemImage: "link")
                .font(Theme.rowTitle)
        } footer: {
            Text("Only the shared project is available. Account settings need a full sign-in.").font(Theme.caption)
        }
    }

    /// Shown until the first load succeeds: the server-backed rows below are disabled meanwhile.
    @ViewBuilder
    private var loadStatus: some View {
        if !model.loaded {
            Section {
                if let error = model.loadError {
                    Text("Couldn\u{2019}t load your settings: \(error)").foregroundStyle(Color(.destructive))
                    Button("Retry") { Task { await model.load() } }
                } else {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Loading settings\u{2026}").foregroundStyle(Color(.mutedForeground))
                    }
                }
            }
        }
    }

    private var syncSection: some View {
        Section {
            NavigationLink { OutboxView(services: services) } label: {
                SettingsLabel("Sync queue", symbol: "arrow.triangle.2.circlepath", token: .sky500)
            }
            Button {
                fullSyncing = true
                Task {
                    await services.fullRefresh()
                    fullSyncing = false
                }
            } label: {
                SettingsLabel(fullSyncing ? "Syncing\u{2026}" : "Full sync", symbol: "arrow.clockwise", token: .sky500)
            }
            .disabled(fullSyncing)
        } header: {
            Text("Sync")
        } footer: {
            Text("Changes made on this device that are waiting to reach the server. Full sync fetches everything "
                + "again and keeps changes that have not synced yet.").font(Theme.caption)
        }
    }

    private var storageSection: some View {
        Section("Storage") {
            LabeledContent("Cached backgrounds", value: "\(model.backgroundCount)")
            Button("Clear cached backgrounds") { model.clearBackgrounds() }
                .disabled(model.backgroundCount == 0)
        }
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        guard let build = info?["CFBundleVersion"] as? String, build != short else { return short }
        return "\(short) (\(build))"
    }

    private var aboutSection: some View {
        Section("About") {
            LabeledContent("Version", value: Self.version)
            if !model.server.isEmpty {
                LabeledContent("Server", value: model.server)
            }
        }
    }
}

extension SettingsView {
#if os(macOS)
    /// The Settings window: one pane per topic on the toolbar, each a system grouped form with exactly the design's
    /// rows (`MacSettingsPanes`).
    private var macTabs: some View {
        TabView {
            pane("General", "gearshape") {
                if isLinkShare { linkShareNotice }
                loadStatus
                MacGeneralPane(model: model, prefs: prefs, projects: projects, serverEditable: !isLinkShare)
                // The iPhone's other General and Photo capture rows, as sections of their own.
                MacGeneralMoreSections(model: model, prefs: prefs, projects: projects, serverEditable: !isLinkShare)
            }
            pane("Customise", "slider.horizontal.3") {
                MacCustomisePane(prefs: prefs)
            }
            pane("Account", "person.crop.circle") {
                if isLinkShare {
                    linkShareNotice
                } else {
                    MacAccountPane(services: services, model: model, onSignOut: onSignOut)
                }
                if let message = model.errorMessage {
                    Section { Text(message).foregroundStyle(Color(.destructive)) }
                }
            }
            pane("Notifications", "bell") {
                MacNotificationsPane(services: services, model: model, prefs: prefs)
            }
            pane("Data", "cylinder") {
                MacDataPane(services: services, onSignOut: onSignOut)
                storageSection
                aboutSection
            }
        }
        .task { projects = ProjectTree.visible((try? services.store.projects()) ?? []) }
        .task { await model.loadIfNeeded() }
    }

    private func pane<Content: View>(_ title: String, _ symbol: String, @ViewBuilder _ content: () -> Content) -> some View {
        // No navigation stack: the tabs are the navigation, and sub-screens open as sheets (MacSettingsSheetLink).
        // Type-erased: five panes of nested sections made one huge view type, a known trigger for compiler
        // crashes in IRGen on this target.
        Form { AnyView(content()) }
            .formStyle(.grouped)
            .contentMargins(.horizontal, 28, for: .scrollContent)
            .tabItem { Label(title, systemImage: symbol) }
    }
#endif
}

/// Settings-app row label: 30pt rounded square in an accent colour with a white glyph.
struct SettingsLabel: View {
    let title: String
    let symbol: String
    let token: ThemeToken

    #if os(macOS)
    private static let glyph: CGFloat = 13
    private static let side: CGFloat = 22
    #else
    private static let glyph: CGFloat = 17
    private static let side: CGFloat = 30
    #endif

    init(_ title: String, symbol: String, token: ThemeToken) {
        self.title = title
        self.symbol = symbol
        self.token = token
    }

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
                .font(.system(size: Self.glyph))
                .foregroundStyle(.white)
                .frame(width: Self.side, height: Self.side)
                .background(Color(token), in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
        }
    }
}

extension Notification.Name {
    /// Posted after the local preferences change so the root view re-reads them.
    static let criaPreferencesChanged = Notification.Name("cria.preferencesChanged")
}
