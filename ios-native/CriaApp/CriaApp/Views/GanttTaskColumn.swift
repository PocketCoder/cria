import CriaKit
import SwiftUI

/// A section's name and how many tasks it holds, on its own row of the chart.
struct GanttHeadingLabel: View {
    let heading: GanttHeading

    var body: some View {
        HStack(spacing: 6) {
            Text(heading.title).font(Theme.rowSubtitle.weight(.semibold)).foregroundStyle(Color(.primary)).lineLimit(1)
            Text("\(heading.count)").font(Theme.caption).monospacedDigit().foregroundStyle(Color(.mutedForeground))
        }
        .padding(.bottom, 7)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(heading.title), \(heading.count) \(heading.count == 1 ? "task" : "tasks")")
        .accessibilityAddTraits(.isHeader)
    }
}

#if os(macOS)
/// The task column beside the timeline (design v2): the list's priority rings and titles, one 40pt row per bar.
struct GanttTaskColumn: View {
    let nodes: [GanttNode]
    let rows: GanttRows
    let height: Double
    let onOpen: (String) -> Void
    /// A row dragged onto another: the moved task and how many rows it travelled.
    let onReorder: (String, Int) -> Void

    var body: some View {
        let headings = Dictionary(rows.headings.map { ($0.row, $0) }, uniquingKeysWith: { first, _ in first })
        LazyVStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: GanttChart.Layout.header)
            ForEach(Array(nodes.enumerated()), id: \.element.taskLocalId) { index, node in
                if let heading = headings[rows.row(of: index) - 1] {
                    GanttHeadingLabel(heading: heading)
                        .padding(.leading, 20)
                        .frame(maxWidth: .infinity, minHeight: GanttChart.Layout.row, alignment: .bottomLeading)
                        .overlay(alignment: .bottom) { Rectangle().fill(Color(.border)).frame(height: 1) }
                }
                Button { onOpen(node.taskLocalId) } label: {
                    HStack(spacing: 10) {
                        ring(node)
                        Text(node.title)
                            .font(.system(size: 13.5))
                            .strikethrough(node.done)
                            .foregroundStyle(node.done ? MacTheme.label2 : Color(.foreground))
                            .lineLimit(1)
                    }
                    .padding(.leading, 20 + Double(node.indentLevel) * 14)
                    .padding(.trailing, 12)
                    .frame(maxWidth: .infinity, minHeight: GanttChart.Layout.row, maxHeight: GanttChart.Layout.row, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .macPointer()
                // Dragging a row onto another moves it there among its siblings; a parent's subtasks ride along with it.
                .draggable(KanbanPayload.make(node.taskLocalId))
                .dropDestination(for: String.self) { items, _ in
                    guard let movedId = items.first.flatMap(KanbanPayload.taskId(from:)),
                          let from = nodes.firstIndex(where: { $0.taskLocalId == movedId }), from != index else { return false }
                    onReorder(movedId, rows.row(of: index) - rows.row(of: from))
                    return true
                }
            }
        }
        .frame(width: GanttChart.Layout.taskColumn, height: height, alignment: .top)
    }

    /// The list's ring: the priority colour, filled with the accent once done. Completing happens in the list.
    private func ring(_ node: GanttNode) -> some View {
        let colour = ThemeToken.priority(node.priority).map { Color($0) } ?? Color(.mutedForeground)
        return Circle()
            .strokeBorder(node.done ? Color(.primary) : colour, lineWidth: 1.5)
            .background(Circle().fill(node.done ? Color(.primary) : .clear))
            .frame(width: 16, height: 16)
            .accessibilityHidden(true)
    }
}
#endif
