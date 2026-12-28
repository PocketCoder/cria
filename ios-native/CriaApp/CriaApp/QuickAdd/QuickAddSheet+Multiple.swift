import CriaKit
import SwiftUI

/// Adding one task, or several: in multiple mode Return queues the typed task (with its date, labels and reminders)
/// and send adds every queued one, subtasks linked to the task above them.
extension QuickAddSheet {
    var canSend: Bool { canSubmit || !queue.isEmpty }

    var sendLabel: String {
        let count = queue.count + (canSubmit ? 1 : 0)
        if count > 1 || multiple { return "Add \(count) task\(count == 1 ? "" : "s")" }
        return addAnother ? "Add and keep open" : "Add task"
    }

    /// Puts the caret in the task name.
    func focusTitle() {
        #if canImport(UIKit)
        focused = nil
        titleFocusRequest += 1
        #else
        focused = .title
        #endif
    }

    func returnPressed() {
        if multiple {
            queueCurrent()
        } else if queue.isEmpty {
            submit()
        } else {
            submitAll()
        }
    }

    func sendPressed() {
        if multiple || !queue.isEmpty { submitAll() } else { submit() }
    }

    /// The typed task with everything set for it, or nil (with the reason shown) when it has nowhere to go.
    func buildItem() -> QuickAddBatchItem? {
        let result = parsed
        // A due date picked by hand wins over the one a typed time range or duration came with.
        let typedSpan = !(picked.contains(.due) && result.startDate != nil)
        let fields = QuickAddFields(
            dueDate: dueISO.isEmpty ? nil : dueISO, priority: priority,
            repeatAfter: result.repeatAfter, repeatMode: result.repeatMode,
            startDate: whenISO.isEmpty ? (typedSpan ? result.startDate : nil) : whenISO,
            endDate: typedSpan ? result.endDate : nil
        )
        guard var input = buildQuickAddInput(
            title: result.title, projectTitle: typedProjectTitle, projects: projects,
            selectedProjectId: projectId.isEmpty ? nil : projectId, fallbackProjectId: baseProjectId, fields: fields
        ) else {
            errorMessage = "Choose a project first."
            return nil
        }
        let description = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !description.isEmpty { input.description = Self.paragraphHTML(description) }
        return QuickAddBatchItem(
            input: input, labelTitles: labelTitles, assigneeUsernames: result.assigneeUsernames,
            reminders: reminders + result.reminders, subtaskTitles: subtasks + [subtaskLine]
        )
    }

    /// Reads a typed subtask line the way the task name is read.
    var parseSubtask: (String) -> QuickAddResult {
        let options = parseOptions
        return { parseQuickAddTask($0, options: options) }
    }

    func submit() {
        guard let item = buildItem() else { return }
        do {
            try services.store.persistQuickAddItem(item, parse: parseSubtask)
            askAboutReminders([item])
            if addAnother { startNext(added: "Added ‘\(item.input.title)’") } else { closeAdded() }
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    private func askAboutReminders(_ items: [QuickAddBatchItem]) {
        guard items.contains(where: { !$0.reminders.isEmpty }) else { return }
        Task { await NotificationPermission.askForReminder() }
    }

    /// Adds the typed task to the list and clears the form for the next one.
    func queueCurrent() {
        guard canSubmit, let item = buildItem() else { return }
        withMotion(.snappy) { queue.append(QueuedQuickAdd(item: item)) }
        startNext(added: nil)
    }

    /// Queues what is typed, then adds every queued task. Each leaves the queue once it is saved, so after a failure
    /// only what is left stays and send can be pressed again without making duplicates.
    func submitAll() {
        if canSubmit {
            errorMessage = nil
            queueCurrent()
            guard errorMessage == nil else { return }
        }
        guard !queue.isEmpty else { return }
        var count = 0
        do {
            for entry in queue {
                count += try services.store.persistQuickAddItem(entry.item, parse: parseSubtask).count
                queue.removeAll { $0.id == entry.id }
                askAboutReminders([entry.item])
            }
            if addAnother { startNext(added: "Added \(count) task\(count == 1 ? "" : "s")") } else { closeAdded() }
        } catch {
            let done = count > 0 ? "Added \(count) task\(count == 1 ? "" : "s"). " : ""
            errorMessage = done + ErrorMessage.text(for: error)
        }
    }

    private func closeAdded() {
        discardDraft()
        closeSheet()
    }

    /// Clears the form for the next task, keeping the project, as desktop's add-and-keep-open does.
    func startNext(added message: String?) {
        skipNextFollow = true
        line = ""
        priority = 0
        dueISO = startingDueISO
        whenISO = ""
        labelTitles = []
        // Set here too: the deadline may not change, and then nothing else brings the default ones back.
        reminders = startingDueISO.isEmpty ? [] : QuickAddDefaults.current().reminders
        picked.subtract([.due, .priority])
        errorMessage = nil
        note = ""
        subtasks = []
        subtaskLine = ""
        addingSubtask = false
        if let message { addedTitle = message }
        focusTitle()
    }

    #if os(macOS)
    var multipleToggle: some View {
        Button { multiple.toggle() } label: {
            Image(systemName: "list.bullet")
                .font(.body.weight(.semibold))
                .frame(width: Theme.roundButton, height: Theme.roundButton)
                .foregroundStyle(multiple ? Color(.primaryForeground) : Color(.primary))
                .background(multiple ? Color(.primary) : Color(.primarySoft), in: Circle())
        }
        .buttonStyle(.plain)
        .macPointer()
        .sensoryFeedback(.selection, trigger: multiple)
        .accessibilityLabel("Add several tasks")
        .accessibilityAddTraits(multiple ? .isSelected : [])
    }

    /// The subtasks typed for this task, then a field for the next one: Return adds it and keeps the field open.
    @ViewBuilder var subtaskSection: some View {
        ForEach(Array(subtasks.enumerated()), id: \.offset) { index, title in
            HStack(spacing: 8) {
                Image(systemName: "arrow.turn.down.right").font(.caption).foregroundStyle(Color(.mutedForeground))
                    .accessibilityHidden(true)
                Text(title).font(Theme.rowSubtitle).lineLimit(1)
                Spacer(minLength: 4)
                Button {
                    withMotion(.snappy) { _ = subtasks.remove(at: index) }
                } label: {
                    Image(systemName: "xmark").frame(width: 28, height: 28).criaHitTarget(drawn: 28, keepsLayout: true)
                }
                .buttonStyle(.borderless)
                .macPointer()
                .foregroundStyle(Color(.mutedForeground))
                .accessibilityLabel("Remove subtask \(title)")
            }
        }
        if addingSubtask {
            HStack(spacing: 8) {
                Image(systemName: "arrow.turn.down.right").font(.caption).foregroundStyle(Color(.mutedForeground))
                    .accessibilityHidden(true)
                TextField("Subtask", text: $subtaskLine)
                    .font(Theme.rowSubtitle)
                    .focused($focused, equals: .subtask)
                    .submitLabel(.next)
                    .onSubmit(addSubtaskLine)
            }
        } else {
            Button {
                addingSubtask = true
                focused = .subtask
            } label: {
                Label("Add subtask", systemImage: "plus").font(.system(size: 13, weight: .medium))
            }
            .buttonStyle(.borderless)
            .macPointer()
            .foregroundStyle(Color(.primary))
            .macHoverable()
        }
    }
    #endif

    /// Return in the subtask field: keeps the title and stays in the field for the next; an empty Return goes back
    /// to the task name.
    func addSubtaskLine() {
        let title = subtaskLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            addingSubtask = false
            focusTitle()
            return
        }
        withMotion(.snappy) { subtasks.append(title) }
        subtaskLine = ""
        // Return ends editing; take the focus back for the next subtask.
        Task { @MainActor in focused = .subtask }
    }
}

/// A task waiting in quick add's list.
struct QueuedQuickAdd: Identifiable {
    let id = UUID()
    var item: QuickAddBatchItem
}

/// The queued tasks above the field, each with its subtask count. Any can be removed.
struct QuickAddQueueList: View {
    @Binding var queue: [QueuedQuickAdd]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(queue.count) to add").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                Spacer()
                Button("Clear", role: .destructive) { withMotion(.snappy) { queue = [] } }
                    .font(Theme.caption)
                    .buttonStyle(.borderless)
                    .macPointer()
            }
            if queue.count > Self.rowsBeforeScrolling {
                ScrollView { rows }.frame(height: Self.scrollHeight)
            } else {
                rows
            }
        }
    }

    #if os(macOS)
    /// The Mac panel lists every queued task; only a list long enough to push the panel off the screen scrolls.
    private static let rowsBeforeScrolling = 15
    private static let scrollHeight: CGFloat = 450
    #else
    /// The iPhone sheet keeps the field in view: past four tasks the list scrolls.
    private static let rowsBeforeScrolling = 4
    private static let scrollHeight: CGFloat = 150
    #endif

    private var rows: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(queue.enumerated()), id: \.element.id) { index, entry in
                row(index, entry)
            }
        }
    }

    private func row(_ index: Int, _ entry: QueuedQuickAdd) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "circle")
                .font(.caption)
                .foregroundStyle(Color(.mutedForeground))
                .accessibilityHidden(true)
            Text(entry.item.input.title).font(Theme.rowSubtitle).lineLimit(1)
            let subtaskCount = entry.item.subtaskTitles.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count
            if subtaskCount > 0 {
                Text("\(subtaskCount) subtask\(subtaskCount == 1 ? "" : "s")").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
            Spacer(minLength: 4)
            Button {
                withMotion(.snappy) { _ = queue.remove(at: index) }
            } label: {
                Image(systemName: "xmark").frame(width: 28, height: 28).criaHitTarget(drawn: 28, keepsLayout: true)
            }
            .macPointer()
            .accessibilityLabel("Remove \(entry.item.input.title)")
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Color(.foreground))
    }
}
