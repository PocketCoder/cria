import CriaKit
import SwiftUI

/// Tasks with no dates. Tapping one opens it to set dates; dragging one onto the chart schedules it from the day it
/// lands on.
struct GanttTray: View {
    let services: AppServices
    let nodes: [GanttNode]
    let today: Int
    /// Opens the "No dates" mode.
    let onTriage: () -> Void
    @Environment(UndoCenter.self) private var undo: UndoCenter?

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
        _ = try? undo.setGanttDates(
            services, taskLocalId: node.taskLocalId, start: today, end: today + GanttMetrics.defaultSpanDays - 1
        )
    }
}
