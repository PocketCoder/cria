import CriaKit
import SwiftUI

/// Settings: a sheet on the iPhone whose first screen lists the topics, a window with a sidebar of them on the Mac
/// (`MacSettingsView`). Each topic's rows are written once, in its own file, and used by both.
struct SettingsView: View {
    let services: AppServices
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    @State private var model: SettingsModel
    @State private var prefs: PreferencesModel
    @State private var sync = SyncOverview()
    @State private var projects: [ProjectRecord] = []

    init(services: AppServices, onSignOut: @escaping (_ wipeLocalData: Bool) -> Void) {
        self.services = services
        self.onSignOut = onSignOut
        _model = State(initialValue: SettingsModel(services: services))
        _prefs = State(initialValue: PreferencesModel(services: services))
    }

    var body: some View {
        content
            .onAppear { prefs.followServerChanges() }
            .task { projects = ProjectTree.visible((try? services.store.projects()) ?? []) }
            // Once, not on every pop from a pushed screen: a reload then could race an in-flight save and revert it.
            .task { await model.loadIfNeeded() }
            .task { await sync.followStatus(services) }
            .task { await sync.followQueue(services) }
    }

    private var content: some View {
        #if os(macOS)
        MacSettingsView(services: services, model: model, prefs: prefs, sync: sync, projects: projects, onSignOut: onSignOut)
        #else
        PhoneSettingsView(services: services, model: model, prefs: prefs, sync: sync, projects: projects, onSignOut: onSignOut)
        #endif
    }

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        guard let build = info?["CFBundleVersion"] as? String, build != short else { return short }
        return "\(short) (\(build))"
    }
}

extension Notification.Name {
    /// Posted after the local preferences change so the root view re-reads them.
    static let criaPreferencesChanged = Notification.Name("cria.preferencesChanged")
}

#if os(iOS)
/// The first Settings screen on the iPhone: the account, how Cria works, the account's services, and sign out.
private struct PhoneSettingsView: View {
    let services: AppServices
    let model: SettingsModel
    let prefs: PreferencesModel
    let sync: SyncOverview
    let projects: [ProjectRecord]
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    /// Nil until the system has said whether notifications may be delivered.
    @State private var notificationsAllowed: Bool?
    /// A link-share session has no account: the account screens and server-backed preferences would only fail.
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                if isLinkShare { LinkShareNotice() } else { accountCard }
                SettingsLoadSection(model: model)
                appSection
                accountSection
                SettingsErrorSection(message: model.errorMessage)
                Section {
                    Button("Sign out", role: .destructive) { onSignOut(false) }
                } footer: {
                    Text("Cria \(SettingsView.version)")
                }
            }
            .criaSurface()
            .tint(Color(.primary))
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }.modifier(CriaProminentToolbarButton())
                }
            }
            // Runs again on coming back from the Notifications screen, where the answer can change.
            .task { notificationsAllowed = await NotificationPermission.status().allowsDelivery }
            .refreshable { await model.load() }
        }
    }

    private var accountCard: some View {
        Section {
            NavigationLink {
                SettingsScreen("Account", model: model) { AccountSections(services: services, model: model) }
            } label: {
                HStack(spacing: 14) {
                    AccountInitials(name: displayName)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(displayName).font(Theme.headline)
                        Text(URL(string: model.server)?.host() ?? model.server)
                            .font(Theme.caption)
                            .foregroundStyle(Color(.mutedForeground))
                    }
                }
                .frame(minHeight: 64)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var displayName: String { model.general.name.isEmpty ? model.username : model.general.name }

    private var appSection: some View {
        Section {
            NavigationLink {
                SettingsScreen("Appearance", model: model) { AppearanceSections(prefs: prefs) }
            } label: {
                LabeledContent { Text(prefs.value.colorScheme.title) } label: {
                    SettingsLabel("Appearance", symbol: "sun.max", token: .marigold500)
                }
            }
            NavigationLink {
                SettingsScreen("Navigation", model: model) { NavigationSections(prefs: prefs) }
            } label: {
                SettingsLabel("Navigation", symbol: "dock.rectangle", token: .sky500)
            }
            NavigationLink {
                SettingsScreen("New tasks", model: model) {
                    NewTasksSections(model: model, prefs: prefs, projects: projects, serverEditable: !isLinkShare)
                }
            } label: {
                SettingsLabel("New tasks", symbol: "plus.circle", token: .primary)
            }
            NavigationLink {
                SettingsScreen("Dates and time", model: model) {
                    DatesTimeSections(model: model, prefs: prefs, serverEditable: !isLinkShare)
                }
            } label: {
                SettingsLabel("Dates and time", symbol: "calendar", token: .plum500)
            }
            NavigationLink {
                SettingsScreen("Lists and projects", model: model) {
                    ListsProjectsSections(model: model, prefs: prefs, serverEditable: !isLinkShare)
                }
            } label: {
                SettingsLabel("Lists and projects", symbol: "list.bullet", token: .meadow500)
            }
            NavigationLink {
                SettingsScreen("Notifications", model: model) {
                    NotificationSections(services: services, model: model, prefs: prefs, onClose: { dismiss() })
                }
            } label: {
                LabeledContent { Text(notificationsValue) } label: {
                    SettingsLabel("Notifications", symbol: "bell", token: .coral500)
                }
            }
        }
    }

    private var notificationsValue: String {
        guard let notificationsAllowed else { return "" }
        return prefs.value.notificationsEnabled && notificationsAllowed ? "On" : "Off"
    }

    private var accountSection: some View {
        Section {
            if !isLinkShare {
                NavigationLink {
                    SettingsScreen("Security", model: model) { SecuritySections(services: services, onSignOut: onSignOut) }
                } label: {
                    SettingsLabel("Security", symbol: "checkmark.shield")
                }
                NavigationLink { TeamsView(services: services) } label: {
                    SettingsLabel("Teams", symbol: "person.2")
                }
                NavigationLink {
                    SettingsScreen("Connections", model: model) { ConnectionsSections(services: services, model: model) }
                } label: {
                    SettingsLabel("Connections", symbol: "link")
                }
            }
            NavigationLink {
                SettingsScreen("Sync and data", model: model) {
                    SyncDataSections(services: services, model: model, sync: sync, onSignOut: onSignOut)
                }
            } label: {
                LabeledContent { Text(sync.summary) } label: {
                    SettingsLabel("Sync and data", symbol: "arrow.triangle.2.circlepath")
                }
            }
        }
    }
}
#endif
