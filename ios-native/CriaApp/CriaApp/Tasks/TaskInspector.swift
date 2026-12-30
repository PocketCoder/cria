import CriaKit
import SwiftUI

/// The task title's ring and type: the iOS sizes, or the Mac inspector's (a 20pt ring, SF 18 semibold).
enum TaskInspectorStyle {
    #if os(macOS)
    static let ringSize: CGFloat = 20
    static let titleFont = Font.system(size: 18, weight: .semibold)
    #else
    static let ringSize: CGFloat = 26
    static let titleFont = Theme.title
    #endif
}

#if os(macOS)
extension TaskDetailView {
    /// The inspector under the title and description: the rows of the fields that hold a value, then Add chips for
    /// the rest. Progress and colour are in the ••• menu.
    @ViewBuilder
    func inspectorFields(_ task: TaskRecord) -> some View {
        Section {
            // One row, so the form draws no separator between the box and the chips.
            VStack(alignment: .leading, spacing: 12) {
                fieldBox(task)
                addChips(task)
            }
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
    }

    /// The inspector's field box. Every value writes through the same paths as the iOS rows: `apply`, the date and
    /// repeat sheets, and the label picker.
    func fieldBox(_ task: TaskRecord) -> some View {
        TaskInspectorFieldBox(
            services: services, task: task, labels: live.value.labels, presence: presence(task),
            reminders: feeds.reminders.value, assignees: feeds.assignees.value, state: sheets,
            apply: { _ = apply($0) },
            onPickDate: { editingDate = $0 },
            onCustomRepeat: { editingRepeat = true },
            onEditLabels: { showLabels = true }
        )
    }
}

/// The rows of the fields that hold a value, in one `cell` box with hairlines between rows: Dates (with Repeat and
/// Reminders under it), Priority, Labels and Assignees. The project is the header's pop-up.
struct TaskInspectorFieldBox: View {
    let services: AppServices
    let task: TaskRecord
    let labels: [LabelRecord]
    let presence: TaskFieldPresence
    let reminders: [ReminderRecord]
    let assignees: [AssigneeRecord]
    let state: TaskDetailPresentation
    let apply: (TaskPatch) -> Void
    let onPickDate: (TaskDateField) -> Void
    let onCustomRepeat: () -> Void
    let onEditLabels: () -> Void
    @Environment(\.dateDisplay) private var dateDisplay

    private static let order: [TaskFieldKind] = [.dates, .repeating, .reminder, .priority, .labels, .assignee]

    var body: some View {
        let shown = Self.order.filter(presence.shows)
        if !shown.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(shown.enumerated()), id: \.element) { index, kind in
                    if index > 0 { Divider() }
                    row(kind)
                }
            }
            .modifier(InspectorFieldBoxStyle())
        }
    }

    @ViewBuilder private func row(_ kind: TaskFieldKind) -> some View {
        switch kind {
        case .dates:
            InspectorFieldRow(title: "Dates", systemImage: TaskSymbol.due) { datesMenu }
        case .repeating:
            InspectorFieldRow(title: "Repeat", systemImage: "repeat", indent: indent) { repeatMenu }
        case .reminder:
            InspectorFieldRow(title: "Reminders", systemImage: "bell", indent: indent) {
                InspectorRemindersValue(services: services, task: task, reminders: reminders, state: state)
            }
        case .priority:
            InspectorFieldRow(title: "Priority", systemImage: TaskSymbol.priority) { priorityMenu }
        case .labels:
            InspectorFieldRow(title: "Labels", systemImage: "tag") {
                InspectorLabelsValue(services: services, taskLocalId: task.localId, labels: labels, onEditLabels: onEditLabels)
            }
        case .assignee:
            InspectorFieldRow(title: "Assignees", systemImage: "person.2") { assigneesValue }
        }
    }

    /// Repeat and Reminders sit under the Dates row when there is one: their names are indented, not their values.
    private var indent: CGFloat { presence.hasDates ? 16 : 0 }

    private func summary(_ text: String) -> some View {
        Text(text).font(.system(size: 13)).foregroundStyle(MacTheme.label2).lineLimit(1)
    }

    /// The due date, or the start and end span, or both. The menu sets any of them.
    private var datesMenu: some View {
        let iso = task.dueDate.flatMap { $0.isEmpty ? nil : $0 }
        let overdue = iso.map { DueDates.isDeadlinePressing($0, now: Date()) && !task.done } ?? false
        return InspectorPopUp(text: TaskDatesSummary.text(task, display: dateDisplay), tint: overdue ? MacTheme.coral : .primary) {
            TaskDatesMenuItems(task: task, apply: apply, onPickDate: onPickDate)
            if iso != nil && !task.done {
                // Moves the due date on, keeping its time; the reminders stay as they are.
                Menu("Postpone") {
                    ForEach(DeferPreset.allCases, id: \.self) { preset in
                        Button(preset.title) { apply(TaskPatch(dueDate: preset.dueDate(from: task.dueDate))) }
                    }
                }
            }
        }
    }

    private var repeatMenu: some View {
        let label = RepeatLabel.label(repeatAfter: task.repeatAfter, repeatMode: task.repeatMode)
        return InspectorPopUp(text: label.isEmpty ? "Never" : label) {
            ForEach(RepeatChoice.presets) { choice in
                Button(choice.title) {
                    var patch = TaskPatch()
                    patch.repeatAfter = choice.repeatAfter
                    patch.repeatMode = choice.repeatMode
                    apply(patch)
                }
            }
            Divider()
            Button("Custom…", action: onCustomRepeat)
        }
    }

    private var priorityMenu: some View {
        let names = TableCells.priorityNames
        let name = names.indices.contains(task.priority) ? names[task.priority] : "\(task.priority)"
        return InspectorPopUp(text: name) {
            ForEach(names.indices.reversed(), id: \.self) { level in
                Toggle(names[level], isOn: Binding(get: { task.priority == level }, set: { isOn in
                    if isOn { apply(TaskPatch(priority: level)) }
                }))
            }
        }
    }

    /// Overlapping 22pt avatars with a 2pt ring, or "None"; either opens the assignee search.
    private var assigneesValue: some View {
        Button { state.assigning = true } label: {
            if assignees.isEmpty {
                summary("None")
            } else {
                HStack(spacing: -2) {
                    ForEach(assignees.prefix(5)) { person in
                        Text(initials(person))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(.primaryForeground))
                            .frame(width: 26, height: 26)
                            .background(Color(.primary), in: Circle())
                            .overlay(Circle().strokeBorder(MacTheme.cell, lineWidth: 2))
                            .help(person.displayName ?? person.username ?? "")
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .macPointer()
        .accessibilityLabel(assignees.isEmpty ? "No assignees, add one" : "Assignees, add one")
    }

    private func initials(_ person: AssigneeRecord) -> String {
        let name = person.displayName ?? person.username ?? "?"
        let parts = name.split(separator: " ").prefix(2).compactMap(\.first)
        return parts.isEmpty ? "?" : String(parts).uppercased()
    }
}

/// "Created 2 Oct · Updated today at 09:12 · #103", SF 11 in `label3`.
struct TaskInspectorFooter: View {
    let task: TaskRecord

    var body: some View {
        Text(parts.joined(separator: " · "))
            .font(.system(size: 12))
            .foregroundStyle(MacTheme.label3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var parts: [String] {
        var parts: [String] = []
        if let created = task.createdAt.flatMap(DueDates.parse) {
            parts.append("Created \(created.formatted(.dateTime.day().month(.abbreviated)))")
        }
        if let updated = DueDates.parse(task.updatedAt) {
            parts.append("Updated \(updated.formatted(date: .abbreviated, time: .shortened))")
        }
        if let identifier = task.identifier, !identifier.isEmpty {
            parts.append(identifier)
        } else if let serverId = task.serverId {
            parts.append("#\(serverId)")
        }
        return parts
    }
}
#endif
