import CriaKit
import SwiftUI

/// The Gantt view: a scrolling timeline with day, week and month zoom, task bars you drag to change dates, a today
/// marker and dependency arrows, under the project's section headings when its list has them. Tasks with no dates wait
/// in a tray: tap one to open it, or drag it onto the chart.
struct GanttScreen: View {
    let services: AppServices
    let projectLocalId: String
    /// The project's colour, for bars without one of their own (the Mac's bars).
    var projectColour: String?
    @State private var live: LiveValue<GanttScreenData>
    @AppStorage("cria.gantt.zoom") private var zoom = GanttZoom.days
    /// Bumped by the Today button.
    @State private var todayRequests = 0
    @Environment(\.preferences) private var preferences
    /// Off by default, as in the web app: finished tasks clutter the timeline.
    @AppStorage("cria.gantt.showDone") private var showDone = false
    /// Date range and the no-dates tray, kept on this device (see `GanttFilters`).
    @AppStorage(GanttFilters.storageKey) private var filtersText = ""
    @State private var filtering = false
    /// iOS: when on, a long press then vertical drag on a bar reorders its row (among its siblings) instead of moving its dates.
    /// The Mac drags rows in its task column instead.
    @State private var reordering = false
    @State private var optimistic = OptimisticOrder()
    /// The parent whose children `optimistic` orders; nil for the top-level rows.
    @State private var optimisticParent: String?
    @State private var reorders = 0
    /// The undated tasks being given dates in the "No dates" mode; nil shows the timeline.
    @State private var triage: [GanttNode]?
    @State private var failure: String?
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @Environment(FirstSyncGate.self) private var firstSync: FirstSyncGate?

    init(services: AppServices, projectLocalId: String, projectColour: String? = nil) {
        self.services = services
        self.projectLocalId = projectLocalId
        self.projectColour = projectColour
        let store = services.store
        _live = State(initialValue: LiveValue(initial: GanttScreenData()) {
            observeStore(store, kinds: [.tasks, .projects, .views]) { reading in
                try GanttScreenData.read(reading, projectLocalId: projectLocalId)
            }
        })
    }

    private var dayWidth: Double {
        #if os(macOS)
        zoom.dayWidth(wideDays: true)
        #else
        zoom.dayWidth(wideDays: false)
        #endif
    }
    private var today: Int { GanttTree.localDay(of: Date()) }
    /// The loaded data without finished tasks unless "Show done" is on. The range and arrows follow what is shown.
    private var shown: GanttData {
        showDone ? live.value.gantt : GanttData(nodes: live.value.gantt.nodes.filter { !$0.done }, edges: live.value.gantt.edges)
    }
    private var filters: GanttFilters { GanttFilters.from(stored: filtersText) }
    /// The range the tasks alone would give. A date range chosen in the filters replaces it.
    private var automaticRange: GanttDayRange { shown.dayRange(today: today, minimumDays: zoom.minimumDays) }
    private var range: GanttDayRange { filters.range(automatic: automaticRange) }
    private var storedDatedNodes: [GanttNode] {
        filters.visible(GanttTree.visible(shown.nodes, collapsed: [], showDateless: false), in: range)
    }
    /// The rows in stored order with a just-dropped reorder laid over them until the store catches up.
    private var datedNodes: [GanttNode] {
        let stored = storedDatedNodes
        let siblings = GanttTree.siblingIds(of: optimisticParent, in: stored)
        return GanttTree.reorderSiblingBlocks(stored, parent: optimisticParent, order: optimistic.resolve(siblings))
    }
    /// The rows as drawn: under the list's section headings when the project has sections on (`Customisation.listSections`).
    private var chartRows: (nodes: [GanttNode], rows: GanttRows) {
        let nodes = datedNodes
        guard let project = live.value.project,
              let key = preferences.custom.listSectionsBoard(serverId: project.serverId, localId: project.localId),
              let board = live.value.boards.first(where: { $0.key == key }) else { return (nodes, GanttRows(count: nodes.count)) }
        return GanttRows.sectioned(nodes, sectionOf: board.columnOf, titles: board.columns.map(\.title))
    }
    /// Tasks with no dates at all, whatever the tray filter says.
    private var undated: [GanttNode] { shown.nodes.filter { $0.startDay == nil && $0.endDay == nil } }
    private var datelessNodes: [GanttNode] {
        guard filters.showUndated else { return [] }
        return undated
    }

    var body: some View {
        VStack(spacing: 0) {
            if !live.hasLoaded {
                // Fills the pane while the first read runs, so the header is already pinned at the top.
                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if shown.nodes.isEmpty, let firstSync, !firstSync.isReady {
                FirstSyncNotice(gate: firstSync, services: services)
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if shown.nodes.isEmpty {
                ContentUnavailableView {
                    Label("No tasks yet", systemImage: "chart.bar.doc.horizontal")
                } description: {
                    Text("Tasks with a start and end date or a deadline show on the timeline.")
                }
                // The Mac sizes ContentUnavailableView to its content, which left the header and this card floating
                // mid-window. Fill the pane so the header stays pinned at the top.
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let triage {
                GanttTriage(services: services, nodes: triage, today: today) { self.triage = nil }
            } else {
                timelineBar
                let drawn = chartRows
                GanttChart(
                    services: services, data: shown, nodes: drawn.nodes, rows: drawn.rows, range: range,
                    dayWidth: dayWidth, weekZoom: zoom.isWeekly, todayRequests: todayRequests,
                    projectColour: projectColour, reordering: reordering,
                    onReorder: { id, rows in reorder(id, by: rows) },
                    onSetDates: setDates, onMoveDeadline: moveDeadline
                )
                if !datelessNodes.isEmpty {
                    GanttTray(nodes: datelessNodes, today: today, onSetDates: setDates) { triage = datelessNodes }
                }
            }
        }
        .background(Theme.canvas)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Gantt options", systemImage: "ellipsis.circle") {
                    Toggle("Show done", isOn: $showDone)
                    #if os(iOS)
                    Toggle("Reorder rows", systemImage: "arrow.up.arrow.down", isOn: $reordering)
                    #endif
                    Button("Filters", systemImage: "line.3.horizontal.decrease.circle") { filtering = true }
                    Button("Date tasks without dates", systemImage: "calendar.badge.plus") { triage = undated }
                        .disabled(undated.isEmpty || triage != nil)
                }
            }
        }
        .sheet(isPresented: $filtering) {
            GanttFilterSheet(filters: Binding(get: { filters }, set: { filtersText = $0.stored }), automatic: automaticRange)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: reorders)
        .errorHaptic(failure)
        .failureAlert(message: $failure)
        .task { await live.run() }
    }

    /// Zoom and Today, above the days they act on.
    private var timelineBar: some View {
        HStack(spacing: 12) {
            Picker("Zoom", selection: $zoom) {
                ForEach(GanttZoom.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 280)
            Spacer(minLength: 0)
            Button("Today") { todayRequests += 1 }
                .font(Theme.chip)
                .buttonStyle(.bordered)
                .macPointer()
                // A date range chosen in the filters can leave today out of the chart.
                .disabled(!(range.low...range.high).contains(range.today))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    /// Saves a task's dates with an undo toast. False when the change was refused, and the alert says why.
    private func setDates(_ taskLocalId: String, start: Int, end: Int) -> Bool {
        do {
            try undo.setGanttDates(services, taskLocalId: taskLocalId, start: start, end: end)
            return true
        } catch {
            failure = ErrorMessage.text(for: error)
            return false
        }
    }

    /// Moves a dragged diamond: the task's deadline shifts and it gets no start or end.
    private func moveDeadline(_ node: GanttNode, by days: Int) -> Bool {
        guard let due = node.dueDate, let moved = DueDates.shifted(due, days: days) else { return false }
        do {
            try undo.updateTask(services, localId: node.taskLocalId, patch: TaskPatch(dueDate: moved))
            return true
        } catch {
            failure = ErrorMessage.text(for: error)
            return false
        }
    }

    /// Drops a row `rows` places up or down among its siblings (a subtask stays under its parent) and writes the
    /// positions the way the list view does.
    private func reorder(_ movedId: String, by rows: Int) {
        let drawn = chartRows
        guard let index = drawn.nodes.firstIndex(where: { $0.taskLocalId == movedId }),
              let change = GanttTree.siblingOrder(
                  afterMoving: movedId, rowOffset: drawn.rows.nodeOffset(from: index, rowOffset: rows), in: drawn.nodes
              ) else { return }
        optimisticParent = change.parent
        optimistic.set(change.order, over: GanttTree.siblingIds(of: change.parent, in: storedDatedNodes))
        do {
            guard let viewId = try services.store.listViewLocalId(projectLocalId: projectLocalId) else { return }
            try services.store.applyListReorder(orderedIds: change.order, movedId: movedId, viewLocalId: viewId)
            reorders += 1
        } catch {
            optimistic = OptimisticOrder()
            failure = ErrorMessage.text(for: error)
        }
    }
}

/// What the Gantt reads in one go: the chart, and the project's boards for its section headings.
struct GanttScreenData: Equatable, Sendable {
    var gantt = GanttData(nodes: [], edges: [])
    var project: ProjectRecord?
    var boards: [ProjectListBoard] = []

    static func read(_ reading: CriaStore, projectLocalId: String) throws -> GanttScreenData {
        GanttScreenData(
            gantt: try reading.ganttData(projectLocalId: projectLocalId, includeDone: true),
            project: try reading.project(localId: projectLocalId),
            boards: try reading.views(forProject: projectLocalId).filter { $0.viewKind == .kanban }
                .map { try ProjectListBoard.read(reading, view: $0) }
        )
    }
}
