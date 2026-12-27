import CriaKit
import SwiftUI

/// One task bar (design v2): a soft tint with the title inside when it fits and beside it when not, progress filling
/// from the left, a deadline flag at the end (red once pressing) and, for a deadline-only task, a diamond on its day.
/// Dragging the body moves it; the end handles resize, and a readout under it gives the new dates. A plain tap opens
/// the task.
struct GanttBar: View {
    /// Handles are 16pt each, so a bar narrower than this has no room for them beside its body.
    private static let minimumWidthForHandles: Double = 48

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
                title.fixedSize().offset(x: node.isMilestone ? dayWidth / 2 + 14 : place.width + 8)
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .topLeading) { if let readout { readoutView(readout) } }
        // A milestone is one day wide (the chart sets it on its day), so only the diamond's day takes taps.
        .frame(width: node.isMilestone ? dayWidth : place.width, height: height)
        .contentShape(Rectangle())
        .macPointer()
        .onTapGesture {
            if let lastDragAt, Date().timeIntervalSince(lastDragAt) < Self.tapSuppression { return }
            onOpen()
        }
        // A long press first, so a scroll that starts on a bar scrolls instead of moving it and changing its dates.
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.25)
                .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
                .onChanged { value in
                    if case .second(true, let moving?) = value { update(.move, translation: moving.translation.width) }
                }
                .onEnded { _ in finish() },
            including: canReorder || node.isMilestone ? .none : .all
        )
        .simultaneousGesture(reorderGesture, including: canReorder ? .all : .none)
        .offset(y: rowDrag)
        .zIndex(rowDrag == 0 ? 0 : 1)
        .overlay(alignment: .leading) { if !reordering && !node.isMilestone { handle(.resizeStart) } }
        .overlay(alignment: .trailing) { if !reordering && !node.isMilestone { handle(.resizeEnd) } }
        // A tick as this bar's dates move by a whole day while it is dragged, a light impact when it is let go.
        .sensoryFeedback(trigger: movingDays) { old, new in old != nil && new != nil ? SensoryFeedback.selection : nil }
        .sensoryFeedback(.impact(weight: .light), trigger: commits)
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
        return GanttGeometry.readout(start: days.start, end: days.end)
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

    private func update(_ mode: GanttDragMode, translation: Double) {
        lastDragAt = Date()
        drag = GanttDrag(
            taskLocalId: place.taskLocalId, mode: mode, originalStart: place.resolved.start,
            originalEnd: place.resolved.end, deltaDays: Int((translation / dayWidth).rounded())
        )
    }

    private func finish() {
        defer { drag = nil }
        guard let finished = drag else { return }
        lastDragAt = Date()
        let days = GanttGeometry.apply(finished)
        if days.start != finished.originalStart || days.end != finished.originalEnd {
            if onCommit(days.start, days.end) { commits += 1 }
        }
    }
}
