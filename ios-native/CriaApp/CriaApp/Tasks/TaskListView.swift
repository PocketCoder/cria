import CriaKit
import SwiftUI

/// A live task list for favourites or a label. Rows update from database changes. The Display sheet sets the grouping,
/// sort, filters and whether completed tasks show, per list. Subtasks sit under their parent when both are in the same
/// section, and a parent's children can be collapsed.
struct TaskListView: View {
    let services: AppServices
    /// Holds "No tasks" back until the first task pull.
    @Environment(FirstSyncGate.self) private var firstSync: FirstSyncGate?
    let source: TaskListSource
    let title: String
    @State private var live: LiveValue<TaskListSnapshot>
    @State private var display: DisplayModel
    @State private var selection = TaskSelection()
    /// Settings > Lists and projects > Show completed: what a list does until its Display sheet says otherwise.
    @AppStorage("cria.taskList.showDone") private var showDone = true
    @State private var failure: String?
    /// Parents whose subtasks are hidden, for this screen only.
    @State private var collapsed: Set<String> = []
    @Environment(\.inlineTaskState) private var inline
    /// The label being edited from the toolbar, and its new title once saved (the route passes the old one).
    @State private var labelEditor: LabelEditTarget?
    @State private var renamedTitle: String?
    #if os(macOS)
    /// Rows completed here, kept struck through until the screen goes, even with completed tasks hidden.
    @State private var recent = RecentlyCompleted()
    #endif

    init(services: AppServices, source: TaskListSource, title: String) {
        self.services = services
        self.source = source
        self.title = title
        _display = State(initialValue: DisplayModel(key: .taskList(source)))
        let store = services.store
        _live = State(initialValue: LiveValue(initial: TaskListSnapshot()) {
            observeStore(store, kinds: [.tasks, .labels, .projects]) { reading in
                try TaskListNesting.snapshot(reading, items: reading.taskItems(source, includeDone: true))
            }
        })
    }

    /// A section's rows, without the subtasks an open card is showing itself.
    private func rows(_ items: [TaskListItem]) -> [NestedTaskItem] {
        TaskListNesting.underOpenCard(
            TaskListNesting.rows(items, children: live.value.children, collapsed: collapsed), inline
        )
    }

    private var sections: [DisplaySection] {
        let showCompleted = display.showsCompleted(default: showDone)
        #if os(macOS)
        let sections = DisplayEngine.sections(
            live.value.items, config: display.config, showCompleted: showCompleted || !recent.isEmpty,
            context: display.context(assignees: live.value.assignees)
        )
        return recent.merged(sections, showsCompleted: showCompleted)
        #else
        return DisplayEngine.sections(
            live.value.items, config: display.config, showCompleted: showCompleted,
            context: display.context(assignees: live.value.assignees)
        )
        #endif
    }

    var body: some View {
        let shown = sections
        // Nested once per pass, for the rows and the task order alike.
        let nested = shown.map { (section: $0, rows: self.rows($0.items)) }
        List {
            #if os(macOS)
            if showsProject {
                MacContentHeader(title: renamedTitle ?? title, subtitle: macSubtitle).asListRow()
            }
            #endif
            ForEach(nested, id: \.section.id) { section, rows in
                Section {
                    let edges = TaskGroupEdges(rows)
                    ForEach(rows) { row in
                        TaskRowLink(
                            services: services, item: row.item, showProject: showsProject,
                            tree: TaskListNesting.tree(
                                for: row, progress: live.value.progress, collapsed: $collapsed,
                                parentTitles: live.value.parentTitles, edges: edges
                            )
                        )
                    }
                    #if os(macOS)
                    .environment(\.completionGroup, CompletionGroup(key: section.key, label: section.label))
                    #endif
                } header: {
                    #if os(macOS)
                    if !section.label.isEmpty {
                        MacGroupHeader(title: section.label, count: section.items.filter { !$0.task.done }.count)
                    }
                    #else
                    if !section.label.isEmpty {
                        CriaSectionHeading(section.label)
                    }
                    #endif
                }
            }
            if shown.isEmpty && !live.value.items.isEmpty {
                Section {
                    DisplayNoMatchesRow(
                        hasFilters: display.hasFilters,
                        onReset: { display.update { $0.filters = DisplayFilters() } },
                        onShowCompleted: { display.update { $0.showCompleted = true } }
                    )
                    .criaTaskListRow()
                }
            }
        }
        #if os(macOS)
        // Built once the first read is in: a Mac list filled while on screen drew each row title-high first, then
        // grew it to fit its chips.
        .id(live.value.loaded)
        #endif
        #if os(macOS)
        .environment(\.recentlyCompleted, recent)
        #endif
        .publishesTaskOrder(nested.flatMap { $0.rows.map(\.id) })
        .criaTaskList()
        .overlay {
            if live.value.loaded && live.value.items.isEmpty {
                if let firstSync, !firstSync.isReady {
                    FirstSyncNotice(gate: firstSync, services: services).padding()
                } else {
                    ContentUnavailableView("No tasks", systemImage: "checklist", description: Text(emptyMessage))
                }
            }
        }
        .navigationTitle(renamedTitle ?? title)
        #if os(macOS)
        .macHidesWindowTitle()
        #endif
        .refreshable { await services.refresh() }
        .toolbar {
            DisplaySelectToolbar(
                isCustomised: display.isCustomised, isSelecting: selection.isActive,
                onDisplay: { display.sheetPresented = true }, onSelect: { selection.start() }, onDone: { selection.stop() }
            )
            if let labelLocalId, !selection.isActive {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Options", systemImage: "ellipsis.circle") {
                        Button("Edit label", systemImage: "pencil") { editLabel(labelLocalId) }
                    }
                }
            }
        }
        .sheet(item: $labelEditor) { target in
            LabelEditorSheet(services: services, label: target.label) { renamedTitle = $0.title }
        }
        .quickAdd(services: services, contextProjectId: contextProjectId)
        .displayOptions(display, services: services)
        .taskSelection(selection, services: services)
        .errorHaptic(failure)
        .failureAlert(message: $failure)
        .task { await live.run() }
    }

    private var labelLocalId: String? {
        if case .label(let localId) = source { return localId }
        return nil
    }

    private func editLabel(_ localId: String) {
        do {
            guard let label = try services.store.labels().first(where: { $0.localId == localId }) else { return }
            labelEditor = LabelEditTarget(label: label)
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }

    private var contextProjectId: String? {
        if case .project(let localId) = source { return localId }
        return nil
    }

    private var emptyMessage: String {
        switch source {
        case .favorites: return "Add a task to Favourites to see it here."
        case .unread: return "Tasks with comments you have not read show here."
        case .label: return "No tasks carry this label."
        case .project: return "Nothing here yet."
        }
    }

    #if os(macOS)
    /// The open count under the Mac's large title, once the first read is in.
    private var macSubtitle: String? {
        guard live.value.loaded else { return nil }
        let open = live.value.items.filter { !$0.task.done }.count
        return open == 1 ? "1 task" : "\(open) tasks"
    }
    #endif

    /// The project chip is redundant inside a project.
    private var showsProject: Bool {
        if case .project = source { return false }
        return true
    }
}
