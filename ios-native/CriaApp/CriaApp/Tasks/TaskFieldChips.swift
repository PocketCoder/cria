import CriaKit
import SwiftUI

/// A task field that is either shown as a row (it holds a value) or offered as an Add chip (it does not).
enum TaskFieldKind: String, CaseIterable, Hashable {
    case dates, priority, labels, assignee, reminder, repeating

    var title: String {
        switch self {
        case .dates: "Dates"
        case .priority: "Priority"
        case .labels: "Labels"
        case .assignee: "Assignee"
        case .reminder: "Reminder"
        case .repeating: "Repeat"
        }
    }

    var systemImage: String {
        switch self {
        case .dates: "flag"
        case .priority: TaskSymbol.priority
        case .labels: "tag"
        case .assignee: "person.2"
        case .reminder: "bell"
        case .repeating: "repeat"
        }
    }
}

/// Which fields get a row. Set fields do; Repeat and Reminders also do once the task has a date, under the Dates
/// row. `revealed` holds the fields whose chip was tapped, so their empty row shows with its editor.
struct TaskFieldPresence {
    let task: TaskRecord
    let hasLabels: Bool
    let hasAssignees: Bool
    let hasReminders: Bool
    let revealed: Set<TaskFieldKind>

    var hasDates: Bool { [task.dueDate, task.startDate, task.endDate].contains { !($0 ?? "").isEmpty } }

    func shows(_ kind: TaskFieldKind) -> Bool {
        switch kind {
        case .dates: hasDates
        case .priority: task.priority > 0
        case .labels: hasLabels
        case .assignee: hasAssignees
        case .reminder: hasDates || hasReminders || revealed.contains(.reminder)
        case .repeating: hasDates || task.repeatAfter > 0 || task.repeatMode != 0 || revealed.contains(.repeating)
        }
    }

    var missing: [TaskFieldKind] { TaskFieldKind.allCases.filter { !shows($0) } }
}

/// "Today", "Sat 26 Dec → Tue 29 Dec", or both joined, for the Dates row.
enum TaskDatesSummary {
    static func text(_ task: TaskRecord, display: DateDisplay) -> String {
        let now = Date()
        func label(_ iso: String?) -> String? {
            guard let iso, !iso.isEmpty else { return nil }
            return DueDates.label(iso, now: now, display: display)
        }
        let span: String? = switch (label(task.startDate), label(task.endDate)) {
        case let (start?, end?): "\(start) → \(end)"
        case let (start?, nil): "From \(start)"
        case let (nil, end?): "Until \(end)"
        default: nil
        }
        let parts = [label(task.dueDate), span].compactMap { $0 }
        return parts.isEmpty ? "None" : parts.joined(separator: " · ")
    }
}

/// The due date presets, a date sheet, and the start and end dates: the Dates chip's and the Dates row's menu.
struct TaskDatesMenuItems: View {
    let task: TaskRecord
    let apply: (TaskPatch) -> Void
    let onPickDate: (TaskDateField) -> Void

    var body: some View {
        ForEach(QuickAddDatePreset.allCases, id: \.self) { preset in
            Button(preset.title) { apply(TaskPatch(dueDate: preset.isoWithDefaultTime)) }
        }
        Divider()
        Button("Deadline…") { onPickDate(.due) }
        Button("When…") { onPickDate(.start) }
        Button("End date…") { onPickDate(.end) }
        if !(task.dueDate ?? "").isEmpty {
            // An empty value clears the date, as the date rows do.
            Button("No deadline") { apply(TaskPatch(dueDate: "")) }
        }
    }
}

/// The Add chips for the fields with no value. Dates and Priority are menus that set the value at once; Labels and
/// Assignee open their pickers; Reminder and Repeat show their row, whose editor then adds one.
struct TaskAddChips: View {
    let task: TaskRecord
    let missing: [TaskFieldKind]
    let apply: (TaskPatch) -> Void
    let onPickDate: (TaskDateField) -> Void
    let onEditLabels: () -> Void
    let onAssign: () -> Void
    let onReveal: (TaskFieldKind) -> Void

    var body: some View {
        if !missing.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Add").font(Theme.caption.weight(.semibold)).foregroundStyle(Color(.mutedForeground))
                ChipFlowLayout(spacing: 6) {
                    ForEach(missing, id: \.self) { chip($0) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private func chip(_ kind: TaskFieldKind) -> some View {
        switch kind {
        case .dates:
            Menu { TaskDatesMenuItems(task: task, apply: apply, onPickDate: onPickDate) } label: { label(kind) }
                .modifier(ChipMenuStyle())
        case .priority:
            Menu {
                ForEach((1..<TableCells.priorityNames.count).reversed(), id: \.self) { level in
                    Button(TableCells.priorityNames[level]) { apply(TaskPatch(priority: level)) }
                }
            } label: { label(kind) }
                .modifier(ChipMenuStyle())
        case .labels:
            Button(action: onEditLabels) { label(kind) }.buttonStyle(.plain).macPointer()
        case .assignee:
            Button(action: onAssign) { label(kind) }.buttonStyle(.plain).macPointer()
        case .reminder, .repeating:
            Button { onReveal(kind) } label: { label(kind) }.buttonStyle(.plain).macPointer()
        }
    }

    private func label(_ kind: TaskFieldKind) -> some View {
        CriaChip(text: kind.title, systemImage: kind.systemImage, tint: Color(.mutedForeground))
            .accessibilityLabel("Add \(kind.title.lowercased())")
    }
}

/// A chip that opens a menu: no button chrome or arrow, sized to the chip.
private struct ChipMenuStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .macPointer()
    }
}

/// "↰ Parent title" above a subtask's title; opens the parent the way the relations list does.
struct TaskParentLink: View {
    let relations: [RelationRecord]
    @Environment(\.taskOpener) private var openTask

    var body: some View {
        if let parent = relations.first(where: { $0.kind == "parenttask" }) {
            Group {
                if let parentId = parent.otherTaskLocalId, let openTask {
                    Button { openTask(parentId) } label: { label(parent) }.buttonStyle(.plain).macPointer()
                } else if let parentId = parent.otherTaskLocalId {
                    NavigationLink(value: Route.task(parentId)) { label(parent) }
                } else {
                    label(parent)
                }
            }
            .accessibilityLabel("Parent task, \(parent.otherTitle)")
        }
    }

    private func label(_ parent: RelationRecord) -> some View {
        Label(parent.otherTitle, systemImage: "arrow.turn.left.up")
            .font(Theme.caption)
            .foregroundStyle(Color(.mutedForeground))
            .lineLimit(1)
    }
}

/// What the ••• menu needs for the fields that live there: progress, colour, and the start and end dates.
struct TaskFieldMenuActions {
    let apply: (TaskPatch) -> Bool
    let onPickSpan: () -> Void
    let hasSubtasks: Bool
    let onFollowSubtasks: () -> Void
}

/// Progress, Colour and Start and end, at the top of the task's ••• menu.
struct TaskFieldMenuItems: View {
    let task: TaskRecord
    let actions: TaskFieldMenuActions

    var body: some View {
        Menu("Progress", systemImage: "chart.pie") {
            Picker("Progress", selection: Binding(get: { (task.percentDone * 10).rounded() / 10 }, set: { setProgress($0) })) {
                ForEach(0...10, id: \.self) { step in Text("\(step * 10)%").tag(Double(step) / 10) }
            }
            .pickerStyle(.inline)
            if actions.hasSubtasks && ProgressOverride.isManual(task.localId) {
                Button("Follow subtasks", systemImage: "arrow.triangle.branch", action: actions.onFollowSubtasks)
            }
        }
        Menu("Colour", systemImage: "paintpalette") {
            Picker("Colour", selection: Binding(get: { currentColour }, set: { setColour($0) })) {
                Text("None").tag("")
                ForEach(taskColours.indices, id: \.self) { index in
                    Label { Text(taskColourNames[index]) } icon: { colourSwatch(taskColours[index]) }.tag(taskColours[index])
                }
            }
            .pickerStyle(.inline)
        }
        Toggle("Start and end dates", systemImage: "calendar.badge.clock", isOn: Binding(get: { hasSpan }, set: { setSpan($0) }))
        Divider()
    }

    private var hasSpan: Bool { !(task.startDate ?? "").isEmpty || !(task.endDate ?? "").isEmpty }

    private var currentColour: String {
        task.hexColor?.trimmingCharacters(in: CharacterSet(charactersIn: "# ")).lowercased() ?? ""
    }

    private func setProgress(_ value: Double) {
        var patch = TaskPatch()
        patch.percentDone = value
        // A value set by hand wins over the subtasks until the user hands it back.
        if actions.apply(patch) { ProgressOverride.setManual(task.localId, true) }
    }

    private func setColour(_ hex: String) {
        var patch = TaskPatch()
        patch.hexColor = hex
        _ = actions.apply(patch)
    }

    /// On opens the sheet for both dates; off clears them.
    private func setSpan(_ isOn: Bool) {
        guard !isOn else { return actions.onPickSpan() }
        var patch = TaskPatch()
        patch.startDate = ""
        patch.endDate = ""
        _ = actions.apply(patch)
    }
}
