import CriaKit
import SwiftUI

/// One task on the iPhone table: completion ring, title, then the shown columns as chips.
struct TableCompactRow: View {
    let services: AppServices
    let item: TaskListItem
    let columns: [TableViewColumn]
    let extras: TableExtras
    /// The task's assignees, shown as a chip when the Assignees column is on.
    var assignees: [AssigneeRecord] = []
    /// Set while "Edit cells" is on: label, assignee and date chips then open their picker.
    var onEdit: ((TableCellEdit) -> Void)?
    @Environment(\.dateDisplay) private var dateDisplay
    @Environment(\.colorScheme) private var colorScheme
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @State private var failure: String?
    /// Counts completions from the swipe; the ring plays its own haptic for a tap.
    @State private var completions = 0

    private var task: TaskRecord { item.task }

    var body: some View {
        NavigationLink(value: Route.task(task.localId)) {
            HStack(alignment: .top, spacing: 0) {
                PriorityCheck(priority: task.priority, isDone: task.done) { toggle() }
                VStack(alignment: .leading, spacing: 6) {
                    Text(task.title)
                        .font(Theme.rowTitle)
                        .strikethrough(task.done)
                        .foregroundStyle(task.done ? Color(.mutedForeground) : Color(.foreground))
                        .lineLimit(2)
                    if hasChips {
                        ChipFlowLayout { chips }
                    }
                }
                .padding(.vertical, 10)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
            // Spoken text instead of combining the children, which would read each chip's icon name.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenLabel)
            .accessibilityValue(task.done ? "Done" : "")
        }
        .accessibilityAction(named: task.done ? "Mark not done" : "Mark done") { _ = toggle() }
        .accessibilityActions {
            if let onEdit {
                ForEach(columns.filter(TableEditing.isEditable), id: \.self) { column in
                    Button("Edit \(column.label)") {
                        if let edit = TableEditing.edit(column, task: task.localId) { onEdit(edit) }
                    }
                }
            }
        }
        .swipeActions(edge: .leading) {
            Button(task.done ? "Reopen" : "Done", systemImage: "checkmark") {
                if toggle(), !task.done { completions += 1 }
            }
            .tint(Color(.meadow500))
        }
        .sensoryFeedback(.success, trigger: completions)
        .errorHaptic(failure)
        .failureAlert(message: $failure)
    }

    private var chipColumns: [TableViewColumn] {
        columns.filter { column in
            switch column {
            case .title, .done: return false
            case .assignees: return !assignees.isEmpty
            case .labels: return !item.labels.isEmpty
            // No chip for a task with no comments.
            case .commentCount: return (extras.commentCount(task) ?? 0) > 0
            default: return cellText(column) != nil
            }
        }
    }

    /// The chips drawn: the filled ones, plus every editable column (empty or not) while cells are editable.
    private var displayColumns: [TableViewColumn] {
        columns.filter { chipColumns.contains($0) || (onEdit != nil && TableEditing.isEditable($0)) }
    }

    private var hasChips: Bool { !displayColumns.isEmpty }

    @ViewBuilder private var chips: some View {
        ForEach(displayColumns, id: \.self) { column in
            if let onEdit, TableEditing.isEditable(column) {
                TableEditCell(column: column, item: item, assignees: assignees, compact: true, onEdit: onEdit)
            } else if column == .assignees {
                CriaChip(text: assigneeNames, systemImage: "person", tint: Color(.mutedForeground))
            } else if column == .labels {
                ForEach(item.labels.prefix(3), id: \.localId) { label in
                    CriaChip(
                        text: label.title, systemImage: "tag",
                        tint: LegibleTint.chip(label.hexColor, scheme: colorScheme) ?? Color(.info)
                    )
                }
            } else if let text = cellText(column) {
                CriaChip(text: chipText(column, text), systemImage: Self.icon(column), tint: tint(column))
            }
        }
    }

    /// Title, then each shown column named, e.g. "Buy milk, due Tomorrow, High priority, labels Home, Errands".
    private var spokenLabel: String {
        let parts = chipColumns.compactMap { column -> String? in
            if column == .labels { return "labels " + item.labels.map(\.title).joined(separator: ", ") }
            if column == .assignees { return "assigned to " + assigneeNames }
            guard let text = cellText(column) else { return nil }
            switch column {
            case .priority: return "\(text) priority"
            case .dueDate, .startDate, .endDate, .updated, .created, .doneAt, .createdBy, .commentCount: return chipText(column, text)
            default: return "\(column.label) \(text)"
            }
        }
        return ([task.title] + parts).joined(separator: ", ")
    }

    private var assigneeNames: String { assignees.map(AssigneesSection.name).joined(separator: ", ") }

    private func cellText(_ column: TableViewColumn) -> String? {
        TableCells.text(task, column, projectTitle: item.projectTitle, now: Date(), display: dateDisplay, extras: extras)
    }

    /// Dates say which date they are; the creator and comment count say what they are.
    private func chipText(_ column: TableViewColumn, _ text: String) -> String {
        switch column {
        case .dueDate: return task.dueText(display: dateDisplay) ?? text
        case .startDate: return task.startDate.map { TaskDateText.start($0, now: Date(), display: dateDisplay) } ?? text
        case .endDate: return "Ends \(text)"
        case .updated: return "Updated \(text)"
        case .created: return "Created \(text)"
        case .doneAt: return "Done \(text)"
        case .createdBy: return "By \(text)"
        case .commentCount: return extras.commentCount(task) == 1 ? "1 comment" : "\(text) comments"
        default: return text
        }
    }

    private func tint(_ column: TableViewColumn) -> Color {
        switch column {
        case .dueDate:
            if let due = task.dueDate, !task.done, DueDates.isDeadlinePressing(due, now: Date()) { return Color(.destructive) }
            return Color(.mutedForeground)
        case .priority:
            return ThemeToken.priority(task.priority).map { Color($0) } ?? Color(.mutedForeground)
        default: return Color(.mutedForeground)
        }
    }

    static func icon(_ column: TableViewColumn) -> String? {
        switch column {
        // The number reads "#511" already.
        case .index: return nil
        case .project: return "folder"
        case .priority: return TaskSymbol.priority
        case .percentDone: return "chart.pie"
        case .dueDate: return TaskSymbol.due
        case .startDate: return TaskSymbol.start
        case .endDate: return "calendar"
        case .updated, .created: return "clock"
        case .doneAt: return "checkmark"
        case .createdBy: return "person"
        case .commentCount: return "bubble.left"
        case .title, .done, .labels, .assignees: return nil
        }
    }

    /// False when the change was refused (the alert says why).
    private func toggle() -> Bool {
        do {
            try undo.updateTask(services, localId: task.localId, patch: TaskPatch(done: !task.done))
            return true
        } catch {
            failure = ErrorMessage.text(for: error)
            return false
        }
    }
}
