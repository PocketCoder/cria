import CriaKit
import SwiftUI

/// The Gantt view: a scrolling timeline with day and week zoom, task bars you drag to change dates, a today
/// marker and dependency arrows. Tasks with no dates wait in a tray: tap one to open it, or drag it onto the chart.
struct GanttScreen: View {
    let services: AppServices
    let projectLocalId: String
    /// The project's colour, for bars without one of their own (the Mac's bars).
    var projectColour: String?
    @State private var live: LiveValue<GanttData>
    @AppStorage("cria.gantt.weekZoom") private var weekZoom = false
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
        _live = State(initialValue: LiveValue(initial: GanttData(nodes: [], edges: [])) {
            observeStore(store, kinds: [.tasks, .projects]) { reading in
                try reading.ganttData(projectLocalId: projectLocalId, includeDone: true)
            }
        })
    }

    private var dayWidth: Double {
        #if os(macOS)
        // The Mac design's 56pt day columns.
        weekZoom ? GanttMetrics.weekZoomDayWidth : 56
        #else
        weekZoom ? GanttMetrics.weekZoomDayWidth : GanttMetrics.dayWidth
        #endif
    }
    private var today: Int { GanttTree.localDay(of: Date()) }
    /// The loaded data without finished tasks unless "Show done" is on. The range and arrows follow what is shown.
    private var shown: GanttData {
        showDone ? live.value : GanttData(nodes: live.value.nodes.filter { !$0.done }, edges: live.value.edges)
    }
    private var filters: GanttFilters { GanttFilters.from(stored: filtersText) }
    /// The range the tasks alone would give. A date range chosen in the filters replaces it.
    private var automaticRange: GanttDayRange { shown.dayRange(today: today) }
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
                    Text("Tasks with a start and end date or a due date show on the timeline.")
                }
                // The Mac sizes ContentUnavailableView to its content, which left the header and this card floating
                // mid-window. Fill the pane so the header stays pinned at the top.
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let triage {
                GanttTriage(services: services, nodes: triage, today: today) { self.triage = nil }
            } else {
                GanttChart(
                    data: shown, nodes: datedNodes, range: range,
                    dayWidth: dayWidth, weekZoom: weekZoom, projectColour: projectColour, reordering: reordering,
                    onReorder: { id, rows in reorder(id, by: rows) },
                    onSetDates: setDates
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
                    Picker("Zoom", selection: $weekZoom) {
                        Label("Days", systemImage: "calendar.day.timeline.left").tag(false)
                        Label("Weeks", systemImage: "calendar").tag(true)
                    }
                    Toggle("Show done", isOn: $showDone)
                    #if os(iOS)
                    Toggle("Reorder rows", systemImage: "arrow.up.arrow.down", isOn: $reordering)
                    #endif
                    Button("Filters", systemImage: "line.3.horizontal.decrease.circle") { filtering = true }
                    Button("Date Tasks Without Dates", systemImage: "calendar.badge.plus") { triage = undated }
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

    /// Drops a row `rows` places up or down among its siblings (a subtask stays under its parent) and writes the
    /// positions the way the list view does.
    private func reorder(_ movedId: String, by rows: Int) {
        guard let change = GanttTree.siblingOrder(afterMoving: movedId, rowOffset: rows, in: datedNodes) else { return }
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

/// Tasks with no dates. Tapping one opens it to set dates; dragging one onto the chart schedules it from the day it
/// lands on.
struct GanttTray: View {
    let nodes: [GanttNode]
    let today: Int
    /// Saves a task's start and end day; false when the change was refused.
    let onSetDates: (String, Int, Int) -> Bool
    /// Opens the "No dates" mode.
    let onTriage: () -> Void

    var body: some View {
        #if os(macOS)
        // A floating card of chips: drag one onto a day, or click it to open the task.
        HStack(spacing: 8) {
            Text("No dates \u{00B7} \(nodes.count)")
                .font(Theme.chip.weight(.semibold))
                .foregroundStyle(Color(.mutedForeground))
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(nodes, id: \.taskLocalId) { node in chip(node) }
                }
            }
            .scrollIndicators(.hidden)
            Text("Drag onto a day to schedule")
                .font(Theme.caption)
                .foregroundStyle(Color(.mutedForeground))
                .fixedSize()
            Button("Date \(nodes.count == 1 ? "It" : "All")", action: onTriage)
                .font(Theme.chip)
                .buttonStyle(.borderless)
                .macPointer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(MacTheme.card, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(Color(.border)) }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        #else
        // A pill that opens the "No dates" mode, where each task gets its dates in turn.
        Button(action: onTriage) {
            HStack(spacing: 10) {
                Text("\(nodes.count) without dates")
                    .font(Theme.rowTitle.weight(.semibold))
                    .foregroundStyle(Color(.foreground))
                Text(nodes.prefix(3).map(\.title).joined(separator: ", "))
                    .font(Theme.caption)
                    .foregroundStyle(Color(.mutedForeground))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(Theme.caption)
                    .foregroundStyle(Color(.mutedForeground))
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .background(Color(.cell), in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(Color(.border)) }
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Gives each task without dates its start and end in turn")
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        #endif
    }

    private func chip(_ node: GanttNode) -> some View {
        NavigationLink(value: Route.task(node.taskLocalId)) {
            Text(node.title)
                .font(Theme.chip)
                .lineLimit(1)
                .foregroundStyle(Color(.foreground))
                .padding(.horizontal, 10)
                .frame(minHeight: 28)
                .background(Color(.muted), in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .macPointer()
        .draggable(KanbanPayload.make(node.taskLocalId))
        .contextMenu {
            Button("Schedule from today", systemImage: "calendar") { schedule(node) }
        }
        .accessibilityHint("Opens the task so you can set its dates")
        .accessibilityAction(named: "Schedule from today") { schedule(node) }
    }

    /// Gives a dateless task a default span starting today.
    private func schedule(_ node: GanttNode) {
        _ = onSetDates(node.taskLocalId, today, today + GanttMetrics.defaultSpanDays - 1)
    }
}
