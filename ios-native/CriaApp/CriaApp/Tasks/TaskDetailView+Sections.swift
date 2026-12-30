import CriaKit
import SwiftUI

// The task screen's sections and date sheet, kept apart from TaskDetailView.swift (SwiftLint's file length).
extension TaskDetailView {
    @ViewBuilder
    func section(_ kind: TaskDetailSection, task: TaskRecord) -> some View {
        switch kind {
        #if os(macOS)
        // The inspector's field boxes hold the details, the due date, repeat, reminders and the start and end dates.
        case .details, .when:
            EmptyView()
        #else
        case .details:
            // The priority when set, then Add chips for the empty fields. Progress and colour are in the ••• menu.
            Section {
                if task.priority > 0 { priorityPicker(task) }
                addChips(task)
            }
        case .when:
            let fields = presence(task)
            if fields.shows(.dates) || fields.shows(.reminder) || fields.shows(.repeating) {
                ReminderSection(
                    services: services, task: task, reminders: feeds.reminders.value, state: sheets,
                    showsRepeat: fields.shows(.repeating), onPickDate: { editingDate = $0 }, apply: { apply($0) },
                    onCustomRepeat: { editingRepeat = true }
                )
            }
        #endif
        case .subtasks:
            RelationsSection(services: services, taskLocalId: taskLocalId, relations: feeds.relations.value, state: sheets)
        case .labels:
            #if os(macOS)
            // The field box's Labels row has the chips, and its + popover the Popular one-click labels.
            EmptyView()
            #else
            // Empty, it is the Labels chip.
            if !live.value.labels.isEmpty { labelsSection }
            #endif
        case .assignees:
            // Empty, it is the Assignee chip.
            if !feeds.assignees.value.isEmpty {
                AssigneesSection(services: services, taskLocalId: taskLocalId, assignees: feeds.assignees.value, state: sheets)
            }
        case .attachments:
            AttachmentsSection(
                services: services, taskLocalId: taskLocalId, attachments: feeds.attachments.value, state: sheets,
                coverAttachmentId: task.coverAttachmentServerId
            )
        case .comments:
            CommentsSection(services: services, task: task, comments: feeds.comments.value, state: sheets)
            // Time tracking (pro, API v2): hidden on servers without it.
            TimeEntriesSection(services: services, task: task)
        }
    }

    /// Which fields hold a value, so get a row; the rest are Add chips.
    func presence(_ task: TaskRecord) -> TaskFieldPresence {
        TaskFieldPresence(
            task: task, hasLabels: !live.value.labels.isEmpty, hasAssignees: !feeds.assignees.value.isEmpty,
            hasReminders: !feeds.reminders.value.isEmpty, revealed: revealed
        )
    }

    func addChips(_ task: TaskRecord) -> some View {
        let state = sheets
        return TaskAddChips(
            task: task, missing: presence(task).missing, apply: { _ = apply($0) }, onPickDate: { editingDate = $0 },
            onEditLabels: { showLabels = true }, onAssign: { state.assigning = true },
            onReveal: { kind in withMotion(.snappy) { _ = revealed.insert(kind) } }
        )
    }

    /// Progress, colour and the start and end dates, for the ••• menu.
    var fieldMenuActions: TaskFieldMenuActions {
        let store = services.store
        let state = sheets
        let taskId = taskLocalId
        return TaskFieldMenuActions(
            apply: { apply($0) }, onPickSpan: { pickingSpan = true },
            hasSubtasks: feeds.relations.value.contains { $0.kind == "subtask" },
            onFollowSubtasks: { state.attempt { try store.followSubtaskProgress(taskLocalId: taskId) } }
        )
    }

    /// Moves the task to another project, from the header's or the title's project menu.
    func moveTask(to projectLocalId: String) {
        guard !projectLocalId.isEmpty, projectLocalId != live.value.task?.projectLocalId else { return }
        var patch = TaskPatch()
        patch.projectLocalId = projectLocalId
        apply(patch)
    }

    private func priorityPicker(_ task: TaskRecord) -> some View {
        Picker(selection: Binding(get: { task.priority }, set: { _ = apply(TaskPatch(priority: $0)) })) {
            ForEach(TableCells.priorityNames.indices, id: \.self) { Text(TableCells.priorityNames[$0]).tag($0) }
        } label: {
            Label { Text("Priority") } icon: {
                Image(systemName: TaskSymbol.priority)
                    .foregroundStyle(ThemeToken.priority(task.priority).map { Color($0) } ?? Color(.mutedForeground))
            }
        }
    }

    /// The labels, with Edit. The Mac shows them in the inspector's field box instead.
    @ViewBuilder private var labelsSection: some View {
        Section {
            TaskLabelsRows(services: services, taskLocalId: taskLocalId, labels: live.value.labels)
        } header: {
            HStack {
                Text("Labels")
                Spacer()
                Button("Edit") { showLabels = true }.textCase(nil)
                    .accessibilityLabel("Edit labels")
            }
        }
    }

    /// The date sheet for one field. The due date carries the repeat too, saved in the same patch.
    func dateSheet(_ field: TaskDateField, task: TaskRecord) -> some View {
        let current: String? = switch field {
        case .due: task.dueDate
        case .start: task.startDate
        case .end: task.endDate
        }
        let repeatValue = field == .due ? RepeatValue(after: task.repeatAfter, mode: task.repeatMode) : nil
        return DateSheet(title: field.title, iso: current, repeatValue: repeatValue) { iso, chosenRepeat in
            var patch = TaskPatch()
            switch field {
            case .due: patch.dueDate = iso
            case .start: patch.startDate = iso
            case .end: patch.endDate = iso
            }
            if let chosenRepeat, chosenRepeat != repeatValue {
                patch.repeatAfter = chosenRepeat.after
                patch.repeatMode = chosenRepeat.mode
            }
            apply(patch)
        }
    }
}

extension TaskDetailView {
    /// The Mac's panel header, or iOS's title (the project, whose menu moves the task) and toolbar buttons.
    @ViewBuilder
    func chrome<Content: View>(_ content: Content) -> some View {
        #if os(macOS)
        // A header in the panel, not a `.toolbar`: that one lands in the window toolbar, which re-tiled per task switch.
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                TaskPanelHeader(
                    project: live.value.currentProject, projects: live.value.projects, choices: moveChoices, onMove: moveTask
                ) { headerButtons }
            }
            .modifier(InspectorEntrance())
        #else
        content
            .navigationTitle(live.value.currentProject?.title ?? "Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarTitleMenu {
                Picker("Project", selection: projectSelection) {
                    ForEach(moveChoices, id: \.localId) { Text($0.title).tag($0.localId) }
                }
            }
            .toolbar { ToolbarItemGroup(placement: .topBarTrailing) { headerButtons } }
        #endif
    }

    private var projectSelection: Binding<String> {
        Binding(get: { live.value.task?.projectLocalId ?? "" }, set: { moveTask(to: $0) })
    }
}
