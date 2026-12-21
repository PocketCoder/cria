import CriaKit
import SwiftUI

/// A project's List view, laid out like Today: the header (open count and view pills) in the list, open tasks in
/// one inset-grouped section (or one per group when the Display sheet groups them), completed ones in another, the
/// shared rows and the floating add button. Subtasks sit under their parent within a section and can be collapsed;
/// only top-level rows can be dragged, and only in manual order with nothing grouped or filtered.
struct ProjectListView: View {
    let services: AppServices
    let projectLocalId: String
    let header: ProjectHeader
    @State private var live: LiveValue<ProjectListData>
    @State private var display: DisplayModel
    @State private var selection = TaskSelection()
    /// Settings > General > Show completed: what the list does until its Display sheet says otherwise.
    @AppStorage("cria.taskList.showDone") private var showDone = true
    @State private var optimistic = OptimisticOrder()
    @State private var editMode: EditMode = .inactive
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.preferences) private var preferences
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    /// Holds the empty states back until the first task pull, so a project is not called empty before it has loaded.
    @Environment(FirstSyncGate.self) private var firstSync: FirstSyncGate?
    @State private var failure: String?
    /// Counts finished drags, for the drop haptic.
    @State private var reorders = 0
    /// Parents whose subtasks are hidden, for this screen only.
    @State private var collapsed: Set<String> = []
    #if os(macOS)
    /// The label chosen in the project info rail; nil shows every task.
    @State private var railLabel: String?
    /// The Completed group starts collapsed at the bottom on the Mac.
    @State private var completedOpen = false
    /// Board-column sections folded away, by section key, for this screen only.
    @State private var foldedSections: Set<String> = []
    /// Comment counts by task server id, read once from the server when the list opens (the rows' comment signal).
    @State private var commentCounts: [Int: Int] = [:]
    #endif

    init(services: AppServices, projectLocalId: String, header: ProjectHeader) {
        self.services = services
        self.projectLocalId = projectLocalId
        self.header = header
        _display = State(initialValue: DisplayModel(key: .project(projectLocalId)))
        let store = services.store
        #if os(macOS)
        // A project seen recently starts from its last read, so its tasks show on the first frame.
        let initial = ProjectListCache.value(for: projectLocalId) ?? ProjectListData()
        let remember: @MainActor (ProjectListData) -> Void = { ProjectListCache.store($0, for: projectLocalId) }
        #else
        let initial = ProjectListData()
        let remember: @MainActor (ProjectListData) -> Void = { _ in }
        #endif
        _live = State(initialValue: LiveValue(initial: initial, onValue: remember) {
            // The Mac also reads the board's columns (views) and the rail's figures here, so the rail has no read.
            observeStore(store, kinds: [.tasks, .labels, .projects, .views]) { reading in
                try ProjectListData.read(reading, projectLocalId: projectLocalId)
            }
        })
    }

    private var showCompleted: Bool { display.showsCompleted(default: showDone) }

    private var filtered: [TaskListItem] {
        let shown = DisplayEngine.filtered(
            live.value.snapshot.items, display.config.filters, display.context(assignees: live.value.snapshot.assignees)
        )
        #if os(macOS)
        guard let railLabel else { return shown }
        return shown.filter { item in item.labels.contains { $0.localId == railLabel } }
        #else
        return shown
        #endif
    }

    /// The board whose columns section this list, when the user turned sections on for the project.
    private var sectionsBoard: ProjectListBoard? {
        guard let project = live.value.project else { return nil }
        return live.value.sectionsBoard(preferences.custom.listSectionsBoard(serverId: project.serverId, localId: project.localId))
    }

    /// Manual order: rows can be dragged, and the stored order is the display order. Board sections keep it: a drag
    /// reorders within its section.
    private var isManual: Bool {
        #if os(macOS)
        // A rail label filter hides rows, as the Display filters do.
        if railLabel != nil { return false }
        #endif
        let ungrouped = sectionsBoard != nil || display.config.groupBy == .none
        return display.config.sort.isManual && ungrouped && !display.hasFilters
    }

    private var openItems: [TaskListItem] {
        let open = filtered.filter { !$0.task.done }
        guard isManual else { return DisplayEngine.sorted(open, by: display.config.sort) }
        let byId = Dictionary(open.map { ($0.task.localId, $0) }, uniquingKeysWith: { first, _ in first })
        return optimistic.resolve(open.map(\.task.localId)).compactMap { byId[$0] }
    }

    private var doneItems: [TaskListItem] {
        guard showCompleted else { return [] }
        return DisplayEngine.sorted(filtered.filter(\.task.done), by: display.config.sort)
    }

    /// The open tasks: one section per board column when sections are on, else one per group when the Display sheet
    /// groups them (a label's tasks may appear under several).
    private var openSections: [DisplaySection] {
        if let board = sectionsBoard { return ProjectListGrouping.byColumn(openItems, board: board) }
        return DisplayEngine.grouped(
            openItems, by: display.config.groupBy, context: display.context(assignees: live.value.snapshot.assignees)
        )
    }

    private func rows(_ items: [TaskListItem]) -> [NestedTaskItem] {
        TaskListNesting.rows(items, children: live.value.snapshot.children, collapsed: collapsed)
    }

    var body: some View {
        List {
            Section {} header: { header }
            ForEach(openSections) { section in
                Section {
                    if !isFolded(section) {
                        let sectionRows = rows(section.items)
                        let edges = TaskGroupEdges(sectionRows)
                        ForEach(sectionRows) { row in
                            taskRow(row, edges: edges).moveDisabled(row.depth > 0)
                        }
                        .onMove(perform: isManual ? { move($0, $1, in: section.items) } : nil)
                        #if os(macOS)
                        if let column = ProjectListGrouping.column(of: section, in: sectionsBoard), column.acceptsTasks {
                            ProjectListAddRow(services: services, projectLocalId: projectLocalId, column: column)
                        }
                        #endif
                    }
                } header: {
                    sectionHeader(section)
                }
            }
            if !doneItems.isEmpty {
                Section {
                    if completedShown {
                        let doneRows = rows(doneItems)
                        let edges = TaskGroupEdges(doneRows)
                        ForEach(doneRows) { row in taskRow(row, edges: edges) }
                    }
                } header: {
                    completedHeader
                }
            }
            if display.hasFilters && !live.value.snapshot.items.isEmpty && openItems.isEmpty && doneItems.isEmpty {
                Section {
                    DisplayNoMatchesRow(
                        hasFilters: true,
                        onReset: { display.update { $0.filters = DisplayFilters() } },
                        onShowCompleted: {}
                    )
                }
            }
        }
        #if os(macOS)
        // Built once the first read is in, so rows do not draw title-high and then grow (see TaskListView).
        .id(live.value.snapshot.loaded)
        #endif
        .environment(\.sectionMoves, sectionsBoard.map { SectionMoves(board: $0, move: moveToSection) })
        #if os(macOS)
        // Only the Mac's rows show a comment count, so only the Mac asks the server for them.
        .environment(\.commentCounts, commentCounts)
        .task(id: projectLocalId) {
            let counts = await services.tableCommentCounts(projectLocalId: projectLocalId, viewLocalId: nil).counts
            if !Task.isCancelled, counts != commentCounts { commentCounts = counts }
        }
        #endif
        .publishesTaskOrder(openSections.flatMap { rows($0.items).map(\.id) } + rows(doneItems).map(\.id))
        .onReceive(NotificationCenter.default.publisher(for: .criaMoveTaskInList)) { note in
            guard isManual, let id = note.object as? String, let step = note.userInfo?["step"] as? Int else { return }
            for section in openSections {
                let shown = rows(section.items)
                guard let index = shown.firstIndex(where: { $0.id == id && $0.depth == 0 }) else { continue }
                let target = index + step
                guard shown.indices.contains(target), shown[target].depth == 0 else { return }
                // `move(fromOffsets:toOffset:)` counts the destination before the move, so a step down lands two on.
                move(IndexSet(integer: index), step > 0 ? target + 1 : target, in: section.items)
                return
            }
        }
        .criaTaskList()
        .environment(\.editMode, $editMode)
        .overlay { emptyState.allowsHitTesting(false) }
        .overlay {
            if let firstSync, !firstSync.isReady, live.value.snapshot.loaded, live.value.snapshot.items.isEmpty {
                FirstSyncNotice(gate: firstSync, services: services).padding()
            }
        }
        .refreshable { await services.refresh() }
        .toolbar { toolbar }
        .quickAdd(services: services, contextProjectId: projectLocalId)
        .displayOptions(display, services: services)
        .taskSelection(selection, services: services)
        .sensoryFeedback(.impact(weight: .light), trigger: reorders)
        .errorHaptic(failure)
        .alert("Could not save", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
        .task { await live.run() }
        #if os(macOS)
        .modifier(MacProjectRailHost(
            services: services, projectLocalId: projectLocalId, summary: live.value.rail, labelFilter: $railLabel
        ))
        #endif
    }

    @ViewBuilder private func groupHeader(_ label: String) -> some View {
        if !label.isEmpty {
            CriaSectionHeading(label)
        }
    }

    private func taskRow(_ row: NestedTaskItem, edges: TaskGroupEdges) -> some View {
        TaskRowLink(
            services: services, item: row.item,
            tree: TaskListNesting.tree(
                for: row, progress: live.value.snapshot.progress, collapsed: $collapsed,
                parentTitles: live.value.snapshot.parentTitles, edges: edges
            )
        )
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if editMode.isEditing {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { withAnimation(reduceMotion ? nil : .default) { editMode = .inactive } }
            }
        } else {
            DisplaySelectToolbar(
                isCustomised: display.isCustomised, isSelecting: selection.isActive,
                onDisplay: { display.sheetPresented = true }, onSelect: { selection.start() }, onDone: { selection.stop() }
            )
            // On the Mac rows drag straight away in a manual order (`.onMove`), with no edit mode to enter.
            #if os(iOS)
            let canReorder = isManual && openItems.count > 1
            let project = live.value.boards.isEmpty ? nil : live.value.project
            if (canReorder || project != nil) && !selection.isActive {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Options", systemImage: "ellipsis.circle") {
                        if canReorder {
                            Button("Reorder tasks", systemImage: "arrow.up.arrow.down") {
                                withAnimation(reduceMotion ? nil : .default) { editMode = .active }
                            }
                        }
                        // The Mac has this in the project's menu.
                        if let project { ListSectionsMenu(project: project, services: services) }
                    }
                }
            }
            #endif
        }
    }

    /// Today's empty states: nothing at all, or everything done.
    @ViewBuilder private var emptyState: some View {
        if !(firstSync?.isReady ?? true) {
            EmptyView()
        } else if live.value.snapshot.loaded && live.value.snapshot.items.isEmpty {
            ContentUnavailableView {
                Label("No tasks yet", systemImage: "checklist")
            } description: {
                Text("Tap + to add the first one.")
            }
        } else if openItems.isEmpty && doneItems.isEmpty && !display.hasFilters {
            ContentUnavailableView {
                Label("All clear", systemImage: "party.popper").foregroundStyle(Color(.primary))
            } description: {
                Text("Everything in this project is done.")
            }
        }
    }
}

// MARK: Sections, completed group and reordering

extension ProjectListView {
    /// "Move to Section" from a row's menu: the board's own move, so it syncs, respects a full column and can be undone.
    private func moveToSection(_ taskLocalId: String, _ column: ProjectListColumn) {
        let source = sectionsBoard?.columns.first { $0.kanban.tasks.contains { $0.localId == taskLocalId } }
        do {
            let moved = try services.store.moveCardUndoable(
                taskLocalId: taskLocalId, viewLocalId: column.viewLocalId, source: source?.kanban, target: column.kanban,
                orderedIds: column.kanban.tasks.map(\.localId) + [taskLocalId]
            )
            if moved.result == .blockedByLimit { failure = "\(column.title) is full." }
            undo?.record(moved.undo)
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }

    private func isFolded(_ section: DisplaySection) -> Bool {
        #if os(macOS)
        return sectionsBoard != nil && foldedSections.contains(section.key)
        #else
        return false
        #endif
    }

    /// A board column's header folds its section away; a Display group's is plain text.
    @ViewBuilder private func sectionHeader(_ section: DisplaySection) -> some View {
        #if os(macOS)
        if sectionsBoard != nil, !section.label.isEmpty {
            MacListSectionHeader(
                title: section.label, count: section.items.count,
                folded: Binding(
                    get: { foldedSections.contains(section.key) },
                    set: { fold in
                        if fold { foldedSections.insert(section.key) } else { foldedSections.remove(section.key) }
                    }
                )
            )
        } else {
            groupHeader(section.label)
        }
        #else
        groupHeader(section.label)
        #endif
    }

    #if os(macOS)
    private var completedShown: Bool { completedOpen }

    /// "Completed" with its count, collapsed until clicked.
    private var completedHeader: some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { completedOpen.toggle() }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .rotationEffect(.degrees(completedOpen ? 90 : 0))
                Text("Completed").font(Theme.headline)
                Text("\(doneItems.count)").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
            .foregroundStyle(Color(.foreground))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
        .textCase(nil)
        .accessibilityAddTraits(.isHeader)
        .accessibilityValue(completedOpen ? "Expanded" : "Collapsed")
    }
    #else
    private var completedShown: Bool { true }

    private var completedHeader: some View {
        CriaSectionHeading("Completed", tint: Color(.mutedForeground))
    }
    #endif

    /// Moves an open top-level row, then writes the positions. Subtasks always follow their parent, so only the
    /// top-level order is written; a row dropped inside another's subtasks lands after that parent. Completed tasks
    /// are not part of the manual order.
    /// `sectionItems` is the group the drag happened in (all open tasks when ungrouped); its new order replaces the
    /// same tasks' slots in the whole list.
    private func move(_ indices: IndexSet, _ destination: Int, in sectionItems: [TaskListItem]) {
        var shown = rows(sectionItems)
        guard let first = indices.first, shown.indices.contains(first), shown[first].depth == 0 else { return }
        let moved = shown[first].item.task
        let stored = live.value.snapshot.items.filter { !$0.task.done }.map(\.task.localId)
        let before = Set(shown.filter { $0.depth == 0 }.map(\.id))
        shown.move(fromOffsets: indices, toOffset: destination)
        var reordered = shown.filter { $0.depth == 0 }.map(\.id).makeIterator()
        let roots = rows(openItems).filter { $0.depth == 0 }.map { row in
            before.contains(row.id) ? (reordered.next() ?? row.id) : row.id
        }
        let rootSet = Set(roots)
        // Subtasks keep their stored order after the roots: nesting places them under their parent anyway.
        optimistic.set(roots + stored.filter { !rootSet.contains($0) }, over: stored)
        do {
            guard let viewId = try services.store.listViewLocalId(projectLocalId: projectLocalId) else { return }
            try services.store.applyListReorder(orderedIds: roots, movedId: moved.localId, viewLocalId: viewId)
            reorders += 1
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }
}

extension Notification.Name {
    /// Moves a task one place up (`step` -1) or down (1) in a manually ordered project list (the Mac's ⌃⌘↑ and ⌃⌘↓).
    static let criaMoveTaskInList = Notification.Name("cria.moveTaskInList")
}
