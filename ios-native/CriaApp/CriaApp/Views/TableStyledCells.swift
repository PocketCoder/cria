import CriaKit
import SwiftUI

/// Table cells drawn as the list draws them (design v2): When in marigold, Deadline with its flag (red once today or
/// past), priority as a dot and its name, done as the list's ring.
struct TableStyledCell: View {
    let task: TaskRecord
    let column: TableViewColumn
    let empty: String
    let emptyColour: Color
    @Environment(\.dateDisplay) private var dateDisplay

    var body: some View {
        let now = Date()
        switch column {
        case .startDate:
            if let start = task.startDate {
                let text = DueDates.label(start, now: now, display: dateDisplay)
                Label(text, systemImage: TaskSymbol.when)
                    .labelStyle(TableIconLabel())
                    .foregroundStyle(Color(.warningText))
                    .accessibilityLabel("When: \(dateDisplay == .standard ? text : DueDates.label(start, now: now))")
            } else {
                blank
            }
        case .dueDate:
            if let due = task.dueDate {
                let pressing = DueDates.isDeadlinePressing(due, now: now) && !task.done
                let text = DueDates.label(due, now: now, display: dateDisplay)
                Label(text, systemImage: task.repeatAfter > 0 ? "repeat" : "flag")
                    .labelStyle(TableIconLabel())
                    .foregroundStyle(pressing ? Color(.destructive) : Color(.mutedForeground))
                    .accessibilityLabel("Deadline: \(dateDisplay == .standard ? text : DueDates.label(due, now: now))")
            } else {
                blank
            }
        case .done:
            // The list's ring: the priority colour, filled with the accent once done.
            let ring = ThemeToken.priority(task.priority).map { Color($0) } ?? Color(.mutedForeground)
            doneMark(ring)
                .frame(width: 16, height: 16)
                .accessibilityLabel(task.done ? "Done" : "Not done")
        default:
            if let name = TableCells.priorityName(task.priority), task.priority > 0 {
                let colour = ThemeToken.priority(task.priority).map { Color($0) } ?? Color(.mutedForeground)
                HStack(spacing: 6) {
                    Circle().fill(colour).frame(width: 7, height: 7)
                    Text(name)
                }
                .font(Theme.caption)
                .foregroundStyle(colour)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Priority: \(name)")
            } else {
                blank
            }
        }
    }

    /// The Mac's is the lists' done mark, a tick on the filled ring.
    @ViewBuilder private func doneMark(_ ring: Color) -> some View {
        #if os(macOS)
        MacDoneMark(priority: task.priority, done: task.done)
        #else
        Circle()
            .strokeBorder(task.done ? Color(.primary) : ring, lineWidth: 1.5)
            .background(Circle().fill(task.done ? Color(.primary) : .clear))
        #endif
    }

    private var blank: some View {
        Text(empty).font(Theme.caption).foregroundStyle(emptyColour).accessibilityHidden(true)
    }
}

/// Icon then text in the caption size, the icon a touch smaller.
private struct TableIconLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.system(size: 12))
            configuration.title.font(Theme.caption)
        }
        .lineLimit(1)
    }
}

/// Up to two labels as small chips with their colour dot, then a count.
struct TableLabelChips: View {
    let labels: [LabelRecord]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(labels.prefix(2), id: \.localId) { label in
                HStack(spacing: 4) {
                    Circle().fill(Color(hexString: label.hexColor) ?? Color(.info)).frame(width: 7, height: 7)
                    Text(label.title).lineLimit(1)
                }
                .font(Theme.caption)
                .foregroundStyle(Color(.foreground))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color(.muted), in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            }
            if labels.count > 2 {
                Text("+\(labels.count - 2)").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
        }
    }
}

/// The line under the header (`strong`) and between rows: the border colour, lighter between rows.
struct TableHairline: View {
    let strong: Bool

    var body: some View {
        Rectangle().fill(Color(.border).opacity(strong ? 1 : 0.6)).frame(height: 1)
    }
}

#if os(macOS)
/// The lists' done mark where it only shows the state (the table and the Gantt's task column): the priority ring, filled
/// and ticked once done.
struct MacDoneMark: View {
    let priority: Int
    let done: Bool

    var body: some View {
        let ring = ThemeToken.priority(priority).map { Color($0) } ?? Color(.mutedForeground)
        ZStack {
            Circle().fill(done ? ring : .clear)
            Circle().strokeBorder(ring, lineWidth: 1.5)
            if done {
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .heavy))
                    .foregroundStyle(PriorityCheck.tick(priority))
            }
        }
    }
}
#endif
