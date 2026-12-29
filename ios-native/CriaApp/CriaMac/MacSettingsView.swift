import CriaKit
import SwiftUI

/// The topics in the Settings window's sidebar.
enum MacSettingsTopic: String, CaseIterable, Identifiable {
    case general, appearance, newTasks, datesTime, listsProjects, notifications
    case account, security, teams, connections, syncData

    var id: String { rawValue }

    /// How Cria works, above the gap in the sidebar.
    static let app: [MacSettingsTopic] = [.general, .appearance, .newTasks, .datesTime, .listsProjects, .notifications]
    /// The account and its services. A share link has no account, only the sync state.
    static func account(isLinkShare: Bool) -> [MacSettingsTopic] {
        isLinkShare ? [.syncData] : [.account, .security, .teams, .connections, .syncData]
    }

    var title: String {
        switch self {
        case .general: return "General"
        case .appearance: return "Appearance"
        case .newTasks: return "New tasks"
        case .datesTime: return "Dates and time"
        case .listsProjects: return "Lists and projects"
        case .notifications: return "Notifications"
        case .account: return "Account"
        case .security: return "Security"
        case .teams: return "Teams"
        case .connections: return "Connections"
        case .syncData: return "Sync and data"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .appearance: return "sun.max"
        case .newTasks: return "plus.circle"
        case .datesTime: return "calendar"
        case .listsProjects: return "list.bullet"
        case .notifications: return "bell"
        case .account: return "person"
        case .security: return "checkmark.shield"
        case .teams: return "person.2"
        case .connections: return "link"
        case .syncData: return "arrow.triangle.2.circlepath"
        }
    }
}

/// The Settings window: a solid sidebar of topics and the chosen one beside it. Nothing is pushed; screens under a topic
/// open as sheets (`MacSettingsSheetLink`).
struct MacSettingsView: View {
    let services: AppServices
    let model: SettingsModel
    let prefs: PreferencesModel
    let sync: SyncOverview
    let projects: [ProjectRecord]
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    @State private var topic = MacSettingsTopic.general
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider().ignoresSafeArea()
            detail
        }
    }

    private var sidebar: some View {
        VStack(spacing: 2) {
            ForEach(MacSettingsTopic.app) { item in row(item) }
            Spacer().frame(height: 14)
            ForEach(MacSettingsTopic.account(isLinkShare: isLinkShare)) { item in row(item) }
            Spacer(minLength: 0)
            Text("Cria \(SettingsView.version)")
                .font(.system(size: 12))
                .foregroundStyle(MacTheme.label2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
        }
        .padding(12)
        .frame(width: 212)
        .background { MacTheme.sidebar.ignoresSafeArea() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Settings topics")
    }

    private func row(_ item: MacSettingsTopic) -> some View {
        MacSettingsSidebarRow(topic: item, isSelected: item == topic) { topic = item }
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(topic.title)
                .font(.custom(Theme.brandFont, size: 24))
                .tracking(-0.5)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 36)
                .padding(.top, 12)
            Form {
                if isLinkShare && topic == .general { LinkShareNotice() }
                SettingsLoadSection(model: model)
                // Type-erased: all the panes' nested sections made one huge view type, a known trigger for compiler
                // crashes in IRGen on this target.
                pane
                SettingsErrorSection(message: model.errorMessage)
            }
            .criaSurface()
            .scrollContentBackground(.hidden)
            .contentMargins(.horizontal, 16, for: .scrollContent)
        }
        // A new topic starts at the top, with none of the last one's state.
        .id(topic)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background { MacTheme.window.ignoresSafeArea() }
    }

    private var pane: AnyView {
        switch topic {
        case .general:
            AnyView(MacGeneralSections(prefs: prefs))
        case .appearance:
            AnyView(AppearanceSections(prefs: prefs))
        case .newTasks:
            AnyView(NewTasksSections(model: model, prefs: prefs, projects: projects, serverEditable: !isLinkShare))
        case .datesTime:
            AnyView(DatesTimeSections(model: model, prefs: prefs, serverEditable: !isLinkShare))
        case .listsProjects:
            AnyView(ListsProjectsSections(model: model, prefs: prefs, serverEditable: !isLinkShare))
        case .notifications:
            AnyView(NotificationSections(services: services, model: model, prefs: prefs, onClose: {}))
        case .account:
            AnyView(MacAccountSections(services: services, model: model, onSignOut: onSignOut))
        case .security:
            AnyView(SecuritySections(services: services, onSignOut: onSignOut))
        case .teams:
            AnyView(MacTeamsSections(services: services))
        case .connections:
            AnyView(ConnectionsSections(services: services, model: model))
        case .syncData:
            AnyView(SyncDataSections(services: services, model: model, sync: sync, onSignOut: onSignOut))
        }
    }
}

/// A 32pt row as in the main window's sidebar: `selection` behind the chosen one, `fill` under the pointer.
private struct MacSettingsSidebarRow: View {
    let topic: MacSettingsTopic
    let isSelected: Bool
    let select: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: select) {
            HStack(spacing: 10) {
                Image(systemName: topic.symbol)
                    .foregroundStyle(isSelected ? Color(.primary) : MacTheme.label2)
                    .frame(width: 18)
                Text(topic.title).foregroundStyle(Color(.foreground))
                Spacer(minLength: 0)
            }
            .font(.system(size: 13, weight: isSelected ? .medium : .regular))
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(
                isSelected ? MacTheme.selection : hovering ? MacTheme.fill : Color.clear,
                in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
        .onHover { hovering = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
