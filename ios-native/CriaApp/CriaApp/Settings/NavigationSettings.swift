import CriaKit
import SwiftUI

#if os(iOS)
/// Settings > Navigation: the tab bar, the tab Cria opens on and task counts. Read by `ShellView`. The Mac has the last
/// two under General.
struct NavigationSections: View {
    @Bindable var prefs: PreferencesModel

    private var custom: Customisation { prefs.value.custom }
    private var available: [AppTab] { Customisation.tabChoices.filter { !custom.tabs.contains($0) } }

    var body: some View {
        Section {
            ForEach(custom.tabs, id: \.self) { tab in tabRow(tab) }
                .onMove { from, destination in prefs.value.custom.tabs.move(fromOffsets: from, toOffset: destination) }
                .onDelete { prefs.value.custom.tabs.remove(atOffsets: $0) }
            if !available.isEmpty {
                Menu("Add a tab") {
                    ForEach(available, id: \.self) { tab in
                        Button(tab.title, systemImage: tab.symbol) { prefs.value.custom.tabs.append(tab) }
                    }
                }
                .disabled(custom.tabs.count >= Customisation.maxChosenTabs)
            }
        } header: {
            Text("Tab bar")
        } footer: {
            Text("Drag to reorder, swipe to remove. Browse and Search always stay.")
        }
        Section("Home") {
            Picker("Open Cria on", selection: homeTab) {
                ForEach(custom.barTabs, id: \.self) { Text($0.title).tag($0) }
            }
            Toggle("Same on all devices", isOn: $prefs.value.custom.syncHomeView)
        }
        Section {
            Toggle("Show task counts", isOn: $prefs.value.custom.showTaskCount)
        } footer: {
            Text("Badges Today with what is due or overdue, and Inbox with its open tasks.")
        }
    }

    /// The grip is a picture: the list moves a row that is held and dragged. VoiceOver moves it by actions.
    private func tabRow(_ tab: AppTab) -> some View {
        HStack {
            Label {
                Text(tab.title)
            } icon: {
                Image(systemName: tab.symbol).foregroundStyle(Color(.primary))
            }
            Spacer()
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(Color(.mutedForeground))
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Move up") { move(tab, by: -1) }
        .accessibilityAction(named: "Move down") { move(tab, by: 1) }
    }

    private func move(_ tab: AppTab, by step: Int) {
        guard let index = custom.tabs.firstIndex(of: tab), custom.tabs.indices.contains(index + step) else { return }
        withMotion { prefs.value.custom.tabs.swapAt(index, index + step) }
    }

    private var homeTab: Binding<AppTab> {
        Binding(get: { custom.launchTab }, set: { tab in prefs.value.custom.homeView = tab })
    }
}
#endif

/// Settings > New tasks > Quick add buttons: which fields the bar under the iPhone card shows, and their order. Read by
/// `QuickAddSheet`; fields left out move to its ••• menu.
struct QuickAddSettingsView: View {
    @Bindable var prefs: PreferencesModel

    private var custom: Customisation { prefs.value.custom }
    private var more: [QuickAddAction] { QuickAddAction.allCases.filter { !custom.quickAddActions.contains($0) } }

    var body: some View {
        List {
            Section("In the bar") {
                ForEach(custom.quickAddActions) { action in
                    Label(action.title, systemImage: action.symbol)
                }
                .onMove { from, destination in prefs.value.custom.quickAddActions.move(fromOffsets: from, toOffset: destination) }
                .onDelete { prefs.value.custom.quickAddActions.remove(atOffsets: $0) }
            }
            if !more.isEmpty {
                Section {
                    ForEach(more) { action in
                        Button {
                            prefs.value.custom.quickAddActions.append(action)
                        } label: {
                            Label(action.title, systemImage: action.symbol)
                        }
                    }
                } header: {
                    Text("In the ••• menu")
                } footer: {
                    Text("Tap to add to the bar.")
                }
            }
        }
        .criaSurface()
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Quick add buttons")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension QuickAddAction {
    var symbol: String {
        switch self {
        case .date: return TaskSymbol.due
        case .priority: return TaskSymbol.priority
        case .reminders: return "bell"
        case .labels: return "tag"
        }
    }
}
