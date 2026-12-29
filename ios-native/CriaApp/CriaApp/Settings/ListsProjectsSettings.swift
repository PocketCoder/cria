import CriaKit
import SwiftUI

/// Settings > Lists and projects: what lists show, swipes, how projects and boards open, and what a task does. All but
/// "Open projects in" (Vikunja's own default view) are Cria's settings, kept in `frontend_settings.cria`.
struct ListsProjectsSections: View {
    let model: SettingsModel
    @Bindable var prefs: PreferencesModel
    /// False for a link-share session, which has no account settings to save.
    let serverEditable: Bool
    @AppStorage("cria.taskList.showDone") private var showDone = true

    var body: some View {
        Section("Task lists") {
            Toggle("Show completed", isOn: $showDone)
            #if os(iOS)
            Picker("Swipe right", selection: $prefs.value.custom.swipeRight) {
                ForEach(SwipeAction.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            Picker("Swipe left", selection: $prefs.value.custom.swipeLeft) {
                ForEach(SwipeAction.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            #endif
        }
        Section("Projects") {
            // What a project opens on until a view has been chosen in it.
            Picker("Open projects in", selection: defaultView) {
                Text("First view").tag("first")
                Text("List").tag("list")
                Text("Gantt").tag("gantt")
                Text("Table").tag("table")
                Text("Kanban").tag("kanban")
            }
            .disabled(!model.loaded || !serverEditable)
            Toggle(isOn: $prefs.value.custom.syncProjectViews) {
                SettingRow("Remember the last view", help: "On every device with this on")
            }
            Toggle(isOn: $prefs.value.custom.kanbanSortByDue) {
                SettingRow("Sort boards by due date", help: "Dragging then only changes column")
            }
        }
        Section("Tasks") {
            SettingsLinkRow("Task layout") { TaskLayoutSettingsView(prefs: prefs) }
            Toggle("Reset subtasks on repeat", isOn: $prefs.value.custom.resetSubtasksOnRepeat)
            #if os(iOS)
            // The Mac always uses the browser (`LinkOpener`).
            Picker("Open web links in", selection: $prefs.value.custom.openLinksInApp) {
                Text("Cria").tag(true)
                Text("Default browser").tag(false)
            }
            #endif
        }
    }

    /// Built outside the view builder (see `NewTasksSections`).
    private var defaultView: Binding<String> {
        Binding(get: { model.general.defaultView }, set: { view in Task { await model.setDefaultView(view) } })
    }
}

/// The order of the task screen's sections, by drag. The title and description always come first and Delete last.
/// Read by `TaskDetailView`.
struct TaskLayoutSettingsView: View {
    @Bindable var prefs: PreferencesModel

    var body: some View {
        List {
            Section {
                #if os(macOS)
                ForEach(macOrder) { section in
                    Label(section.title, systemImage: section.symbol)
                }
                .onMove(perform: moveMac)
                #else
                ForEach(prefs.value.taskDetailOrder) { section in
                    Label(section.title, systemImage: section.symbol)
                }
                .onMove { from, destination in prefs.value.taskDetailOrder.move(fromOffsets: from, toOffset: destination) }
                #endif
            } footer: {
                Text("Drag to reorder. The title and description stay at the top.")
            }
            Section {
                Button("Reset to default") { prefs.value.taskDetailOrder = TaskDetailSection.defaultOrder }
                    .disabled(prefs.value.taskDetailOrder == TaskDetailSection.defaultOrder)
            }
        }
        .criaSurface()
        .environment(\.editMode, .constant(.active))
        .navigationTitle("Task layout")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension TaskDetailSection {
    var symbol: String {
        switch self {
        case .details: return "slider.horizontal.3"
        case .when: return "calendar"
        case .subtasks: return "list.bullet.indent"
        case .labels: return "tag"
        case .assignees: return "person.2"
        case .attachments: return "paperclip"
        case .comments: return "bubble.left.and.bubble.right"
        }
    }
}

#if os(macOS)
extension TaskLayoutSettingsView {
    /// The sections the Mac inspector lays out in order. The field boxes hold the details, dates, reminders and
    /// labels, so those are left out here rather than listed with no effect.
    private static let macSections: Set<TaskDetailSection> = [.subtasks, .assignees, .attachments, .comments]

    private var macOrder: [TaskDetailSection] {
        prefs.value.taskDetailOrder.filter { Self.macSections.contains($0) }
    }

    /// Moves within the Mac's sections, keeping the others where they are in the stored order.
    private func moveMac(from source: IndexSet, to destination: Int) {
        var moved = macOrder
        moved.move(fromOffsets: source, toOffset: destination)
        var next = moved.makeIterator()
        prefs.value.taskDetailOrder = prefs.value.taskDetailOrder.map { section in
            Self.macSections.contains(section) ? (next.next() ?? section) : section
        }
    }
}
#endif
