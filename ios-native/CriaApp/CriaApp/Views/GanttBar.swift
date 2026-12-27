import CriaKit
import SwiftUI

/// One task bar (design v2): a soft tint with the title inside when it fits and beside it when not, progress filling
/// from the left, a deadline flag at the end (red once pressing) and, for a deadline-only task, a diamond on its day.
/// Press and hold lifts it: dragging then moves it, with a readout of the new dates under it, and on iOS holding still
/// opens the task's actions (a right-click on the Mac). The end handles resize. A plain tap opens the task.
struct GanttBar: View {
    /// Handles are 16pt each, so a bar narrower than this has no room for them beside its body.
    private static let minimumWidthForHandles: Double = 48

    let services: AppServices
    let place: GanttPlacement
    let node: GanttNode
    let dayWidth: Double
    @Binding var drag: GanttDrag?
    /// The bar's height, from the chart's layout.
    let height: Double
    /// The project's colour, used when the task has none.
    var fallbackColour: String?
    var reordering = false
    var onReorder: (Int) -> Void = { _ in }
    /// Told when the bar's row is lifted to reorder and let go, so the chart stops scrolling meanwhile.
    var onLiftRow: (Bool) -> Void = { _ in }
    let onOpen: () -> Void
    /// Saves new start and end days; false when the change was refused.
    let onCommit: (Int, Int) -> Bool
    /// When a gesture last moved the bar. A tap within `tapSuppression` of it is the lift of that drag, not a tap.
    /// A time stamp rather than a flag, so a gesture that is cancelled (no `onEnded`) cannot block taps for good.
    @State private var lastDragAt: Date?
    /// Counts drags that changed the dates, for the drop haptic.
    @State private var commits = 0
    /// The vertical drag of this bar's row while reordering, in points.
    @State private var rowDrag: Double = 0
    /// True while a press has lifted the bar. A gesture state, so it falls back even when the gesture is cancelled.
    @GestureState private var lifted = false
    @GestureState private var rowLifted = false
    /// The lifted bar has been dragged, so letting go is a drop and not a request for the menu.
    @State private var moved = false
    @State private var showsActions = false
    @State private var quickRequest: TaskQuickRequest?
    private static let tapSuppression: TimeInterval = 0.5

    var body: some View {
        ZStack(alignment: .leading) {
            if node.isMilestone {
                milestone
            } else {
                barShape
                if titleFits { title.padding(.leading, 9) }
                if node.dueDate != nil { deadlineFlag.frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 7) }
            }
        }
        .overlay(alignment: .leading) {
            if !titleFits {
                title.fixedSize().offset(x: (node.isMilestone ? Self.milestoneWidth(dayWidth) / 2 + 14 : place.width + 8))
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topLeading) { if let readout { readoutView(readout) } }
        // A milestone is a day wide, or a fingertip when days are narrower (the chart centres it on its day).
        .frame(width: node.isMilestone ? Self.milestoneWidth(dayWidth) : place.width, height: height)
        .contentShape(Rectangle())
        .macPointer()
        .onTapGesture {
            if let lastDragAt, Date().timeIntervalSince(lastDragAt) < Self.tapSuppression { return }
            onOpen()
        }
        // A long press first, so a scroll that starts on a bar scrolls instead of moving it and changing its dates.
        .simultaneousGesture(
            liftGesture,
            including: canReorder ? .none : .all
        )
        .simultaneousGesture(reorderGesture, including: canReorder ? .all : .none)
        .offset(y: rowDrag)
        .zIndex(rowDrag == 0 ? 0 : 1)
        .overlay(alignment: .leading) { if !reordering && !node.isMilestone { handle(.resizeStart) } }
        .overlay(alignment: .trailing) { if !reordering && !node.isMilestone { handle(.resizeEnd) } }
        // A tick as this bar's dates move by a whole day while it is dragged, a light impact when it is let go.
        .sensoryFeedback(trigger: movingDays) { old, new in old != nil && new != nil ? SensoryFeedback.selection : nil }
        .sensoryFeedback(.impact(weight: .light), trigger: commits)
        .sensoryFeedback(trigger: lifted || rowLifted) { _, now in now ? SensoryFeedback.impact(weight: .medium) : nil }
        .onChange(of: lifted) { _, now in liftChanged(now) }
        .onChange(of: rowLifted) { _, now in
            onLiftRow(now)
            if !now { Task { rowDrag = 0 } }
        }
        .task(id: lifted) { await openActionsIfHeld() }
        .modifier(actions)
        .ganttKeyNudge { direction, edge in
            if let next = GanttGeometry.nudge(place.resolved, direction: direction, edge: edge) {
                _ = onCommit(next.start, next.end)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onOpen() }
        // Dragging is not available to VoiceOver, so moving by a day is an action on the bar.
        .accessibilityActions {
            Button("Move row up") { onReorder(-1) }
            Button("Move row down") { onReorder(1) }
            Button("Add subtask") { quickRequest = .subtask }
            if !place.resolved.dateless {
                Button("Move a day earlier") { shift(-1) }
                Button("Move a day later") { shift(1) }
            }
        }
    }

    /// Any row reorders among its siblings; a parent's subtasks ride along with it.
    private var canReorder: Bool { reordering }

    /// Long press, then drag up or down: the row lands where it is let go (see `GanttTree.siblingOrder`).
    private var reorderGesture: some Gesture {
        LongPressGesture(minimumDuration: 0.25)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($rowLifted) { value, state, _ in
                if case .second(true, _) = value { state = true }
            }
            .onChanged { value in
                if case .second(true, let moving?) = value {
                    lastDragAt = Date()
                    rowDrag = moving.translation.height
                }
            }
            .onEnded { _ in
                let rows = Int((rowDrag / GanttChart.Layout.row).rounded())
                lastDragAt = Date()
                rowDrag = 0
                if rows != 0 {
                    commits += 1
                    onReorder(rows)
                }
            }
    }

    /// How many days this bar is dragged by, nil when it is not the one being dragged.
    private var movingDays: Int? {
        drag?.taskLocalId == place.taskLocalId ? drag?.deltaDays : nil
    }

    /// "Task, 3 to 7 June", noting derived or missing dates and a finished task.
    private var spokenLabel: String {
        var parts = [node.title, SpokenText.dayRange(start: place.resolved.start, end: place.resolved.end)]
        if place.isPlaceholder { parts.append(place.resolved.dateless ? "no dates set" : "estimated dates") }
        if node.done { parts.append("done") }
        return parts.joined(separator: ", ")
    }

    private var isDragging: Bool { drag?.taskLocalId == place.taskLocalId }

    /// The task's colour, else (on the Mac) the project's, else the accent.
    private var tint: Color {
        #if os(macOS)
        let hex = place.color ?? fallbackColour
        return hex == nil ? Color(.primary) : MacTheme.projectColour(hex: hex)
        #else
        return Color(hexString: place.color) ?? Color(.primary)
        #endif
    }

    private var barShape: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
        return shape
            .fill(node.done ? Color(.muted) : tint.opacity(place.isPlaceholder ? 0.12 : 0.24))
            .overlay(alignment: .leading) {
                if !node.done && node.percentDone > 0 {
                    tint.opacity(0.3).frame(width: place.width * min(node.percentDone, 1))
                }
            }
            .clipShape(shape)
            .overlay { if isDragging { shape.strokeBorder(Color(.primary), lineWidth: 1.5) } }
            .overlay {
                if isDragging {
                    HStack {
                        grip.offset(x: -3)
                        Spacer(minLength: 0)
                        grip.offset(x: 3)
                    }
                }
            }
    }

    private var grip: some View {
        Capsule().fill(Color(.primary)).frame(width: 6, height: 12)
    }

    /// A deadline-only task: a diamond centred on its day.
    private var milestone: some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(node.done ? Color(.mutedForeground) : tint)
            .frame(width: 14, height: 14)
            .rotationEffect(.degrees(45))
            .frame(maxWidth: .infinity)
    }

    private var title: some View {
        Text(node.title)
            .font(Theme.caption.weight(.medium))
            .strikethrough(node.done)
            .foregroundStyle(node.done ? Color(.mutedForeground) : Color(.foreground))
            .lineLimit(1)
            // Rows are a fixed height, so very large text would spill out of the bar; the label caps instead.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// Whether the title fits inside the bar, from an average character width; past that it sits beside the bar.
    private var titleFits: Bool {
        guard !node.isMilestone else { return false }
        let flag: Double = node.dueDate == nil ? 0 : 18
        return place.width >= Double(node.title.count) * 7.2 + 18 + flag
    }

    private var deadlineFlag: some View {
        let pressing = node.dueDate.map { DueDates.isDeadlinePressing($0, now: Date()) } ?? false
        return Image(systemName: pressing ? "flag.fill" : "flag")
            .font(.system(size: 12))
            .foregroundStyle(pressing ? Color(.destructive) : Color(.mutedForeground))
    }

    /// The dates the bar would land on while it is dragged.
    private var readout: String? {
        guard let drag, isDragging else { return nil }
        let days = GanttGeometry.apply(drag)
        // A diamond is one day, its deadline.
        return GanttGeometry.readout(start: node.isMilestone ? days.end : days.start, end: days.end)
    }

    private func readoutView(_ text: String) -> some View {
        Text(text)
            .font(Theme.caption)
            .foregroundStyle(Color(.foreground))
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(.cell), in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).strokeBorder(Color(.border)) }
            .offset(y: height + 6)
            .allowsHitTesting(false)
    }

    private func shift(_ days: Int) {
        _ = onCommit(place.resolved.start + days, place.resolved.end + days)
    }

    /// The resize handle, shown only when the bar is wide enough that it does not cover the whole bar.
    @ViewBuilder private func handle(_ mode: GanttDragMode) -> some View {
        if place.width > Self.minimumWidthForHandles {
            Color.clear.frame(width: 16, height: height).contentShape(Rectangle()).gesture(dragGesture(mode))
        }
    }

    /// Global space: the bar follows the finger, so a gesture measured in the bar's own space would see its
    /// translation shrink as the bar moves and jitter.
    private func dragGesture(_ mode: GanttDragMode) -> some Gesture {
        DragGesture(minimumDistance: GanttMetrics.dragThreshold, coordinateSpace: .global)
            .onChanged { value in update(mode, translation: value.translation.width) }
            .onEnded { _ in finish() }
    }

    func update(_ mode: GanttDragMode, translation: Double) {
        lastDragAt = Date()
        drag = GanttDrag(
            taskLocalId: place.taskLocalId, mode: mode, originalStart: place.resolved.start,
            originalEnd: place.resolved.end, deltaDays: Int((translation / dayWidth).rounded())
        )
    }

    func finish() {
        defer { drag = nil }
        guard let finished = drag else { return }
        lastDragAt = Date()
        let days = GanttGeometry.apply(finished)
        if days.start != finished.originalStart || days.end != finished.originalEnd {
            if onCommit(days.start, days.end) { commits += 1 }
        }
    }
}

// MARK: Press and hold

extension GanttBar {
    /// A diamond's frame: its day, but never narrower than a fingertip can find.
    static func milestoneWidth(_ dayWidth: Double) -> Double { max(dayWidth, 28) }

    /// A long press first, so a scroll that starts on a bar scrolls instead of moving it and changing its dates.
    private var liftGesture: some Gesture {
        LongPressGesture(minimumDuration: 0.25)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($lifted) { value, state, _ in
                if case .second(true, _) = value { state = true }
            }
            .onChanged { value in
                guard case .second(true, let moving?) = value, !showsActions else { return }
                let travel = max(abs(moving.translation.width), abs(moving.translation.height))
                if travel > GanttMetrics.dragThreshold { moved = true }
                if moved { update(.move, translation: moving.translation.width) }
            }
            .onEnded { _ in
                if moved { finish() } else { openActions() }
            }
    }

    /// Lifting shows the bar's outline and dates, and holds the chart still (it does not scroll while `drag` is set).
    private func liftChanged(_ now: Bool) {
        if now {
            moved = false
            update(.move, translation: 0)
        } else {
            // A cancelled gesture sends no `onEnded`. One that did end has already cleared the drag by the next tick.
            Task { if !lifted && isDragging && drag?.mode == .move { drag = nil } }
        }
    }

    private func openActionsIfHeld() async {
        guard lifted else { return }
        try? await Task.sleep(for: .milliseconds(550))
        if !Task.isCancelled && lifted && !moved { openActions() }
    }

    private func openActions() {
        #if os(iOS)
        lastDragAt = Date()
        drag = nil
        showsActions = true
        #else
        finish()
        #endif
    }

    private var actions: some ViewModifier {
        GanttBarActions(
            services: services, target: TaskQuickTarget(node), isPresented: $showsActions, request: $quickRequest,
            onOpen: onOpen
        )
    }
}

/// A bar's actions: a sheet on iOS (see `TaskQuickSheet`), the context menu on the Mac, and the prompts both lead to.
private struct GanttBarActions: ViewModifier {
    let services: AppServices
    let target: TaskQuickTarget
    @Binding var isPresented: Bool
    @Binding var request: TaskQuickRequest?
    let onOpen: () -> Void
    /// Asked for in the sheet, and shown once that has closed.
    @State private var next: TaskQuickRequest?
    @State private var opensNext = false
    @Environment(UndoCenter.self) private var undo: UndoCenter?

    func body(content: Content) -> some View {
        content
            #if os(iOS)
            .sheet(isPresented: $isPresented, onDismiss: showNext) {
                TaskQuickSheet(
                    services: services, target: target, onOpen: { opensNext = true }, onDelete: delete,
                    onRequest: { next = $0 }
                )
            }
            #else
            .contextMenu {
                TaskQuickActions(
                    services: services, target: target, onOpen: onOpen, onDelete: delete, onRequest: { request = $0 }
                )
            }
            #endif
            .modifier(TaskQuickPrompts(services: services, target: target, request: $request))
    }

    private func showNext() {
        request = next
        next = nil
        if opensNext {
            opensNext = false
            onOpen()
        }
    }

    /// Deletes straight away; the Undo toast takes it back.
    private func delete() {
        do {
            if let undo {
                try undo.deleteTask(localId: target.localId, title: target.title)
            } else {
                try services.store.deleteTask(localId: target.localId)
            }
        } catch {
            next = .failed(ErrorMessage.text(for: error))
            #if os(macOS)
            showNext()
            #endif
        }
    }
}
