import CriaKit
import Observation
import SwiftUI

/// What quick add holds and the rules it follows: the typed line with its Quick Add Magic, the pickers that stay in step
/// with it until one is set by hand, the queue of several tasks, and the draft kept for next time. The sheet draws it
/// and looks after focus.
@MainActor
@Observable
final class QuickAddModel {
    /// How the typed line is read, from Settings.
    struct Reading: Equatable {
        var mode = QuickAddMagicMode.default
        var detectDates = true
        var expanded = false
    }

    /// What the sheet does after a send.
    enum Outcome {
        /// Nothing was added, or it failed and `errorMessage` says why.
        case stay
        /// The form is clear for the next task.
        case next
        case close
    }

    var reading = Reading()
    var line = ""
    /// Plain-text description, saved as a paragraph.
    var note = ""
    var projects: [ProjectRecord] = []
    var projectId = ""
    var priority = 0
    var dueISO = ""
    /// The start date picked with its chip; "" for none.
    var startISO = ""
    var labelTitles: [String] = []
    var reminders: [QuickAddReminder] = []
    /// Fields set with a picker: the typed line no longer changes them.
    var picked: Set<QuickAddField> = []
    /// Subtasks typed for the task being added, created under it.
    var subtasks: [String] = []
    var subtaskLine = ""
    var addingSubtask = false
    var queue: [QueuedQuickAdd] = []
    var addAnother = false
    /// Multiple mode: Return queues the task and send adds every queued one. Remembered on this device.
    var multiple: Bool {
        didSet { defaults.set(multiple, forKey: Self.multipleKey) }
    }
    private(set) var addedTitle: String?
    private(set) var errorMessage: String?
    /// Every label, for the chips' colours and the Mac panel's Labels menu.
    private(set) var allLabels: [LabelRecord] = []

    /// The server's default (inbox) project: the remembered one at once, then the server's when it answers.
    private var defaultServerId: Int?
    private var contextProjectId: String?
    private var initialLine = ""
    private var initialDueDate: Date?
    /// Clearing the line after "Add another" must not take the project back out with the typed `+project`.
    @ObservationIgnored private var skipNextFollow = false
    /// What is typed is stored as it changes: from the restore on appearing until it is added or discarded.
    @ObservationIgnored private var draftIsLive = false
    @ObservationIgnored private let defaults: UserDefaults

    private static let multipleKey = "cria.quickAddMultiple"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        multiple = defaults.bool(forKey: Self.multipleKey)
    }

    // MARK: What the line says

    private var parseOptions: QuickAddOptions {
        QuickAddOptions(
            mode: reading.mode, detectDates: reading.detectDates, defaultDueTime: quickAddDefaults.dueTime, expanded: reading.expanded
        )
    }

    /// The account's default due time and reminders, kept in UserDefaults by Settings.
    private var quickAddDefaults: QuickAddDefaults { QuickAddDefaults.current(in: defaults) }

    var parsed: QuickAddResult { parseQuickAddTask(line, options: parseOptions) }

    /// True when the typed line holds Quick Add Magic tokens, so the preview is worth showing.
    var parsedSomething: Bool { parsed.title != line.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The typed `+project`, unless a project was picked over it.
    var typedProjectTitle: String? { picked.contains(.project) ? nil : parsed.projectTitle }

    var projectChip: (title: String?, color: String?) {
        resolveProjectChip(parsedProjectTitle: typedProjectTitle, projects: projects, projectLocalId: projectId)
    }

    private var baseProjectId: String {
        pickFallbackProjectId(projects: projects, selectedLocalId: contextProjectId, defaultServerProjectId: defaultServerId) ?? ""
    }

    var canSubmit: Bool {
        canSubmitQuickAdd(title: parsed.title, projectTitle: typedProjectTitle, projectLocalId: projectId.isEmpty ? nil : projectId)
    }

    var canSend: Bool { canSubmit || !queue.isEmpty }

    var sendLabel: String {
        let count = queue.count + (canSubmit ? 1 : 0)
        if count > 1 || multiple { return "Add \(Ramble.taskCount(count))" }
        return addAnother ? "Add and keep open" : "Add task"
    }

    // MARK: Opening

    /// Starts on the project and day quick add was opened for, then puts back what was left last time.
    func load(from store: CriaStore, contextProjectId: String? = nil, initialLine: String = "", initialDueDate: Date? = nil) {
        self.contextProjectId = contextProjectId
        self.initialLine = initialLine
        self.initialDueDate = initialDueDate
        allLabels = (try? store.labels()) ?? []
        projects = ProjectTree.visible((try? store.projects()) ?? [])
        // Offline the server read never answers, so start on the remembered default (Inbox), not the first project.
        if defaultServerId == nil, let remembered = try? store.rememberedCaptureProjectId() {
            defaultServerId = projects.first { $0.localId == remembered }?.serverId
        }
        projectId = baseProjectId
        if line.isEmpty { line = initialLine }
        if dueISO.isEmpty { dueISO = startingDueISO }
        restoreDraft()
    }

    /// Moves to the server's default project, unless the user or a parsed `+project` has already picked another.
    func adoptDefaultProject(serverId: Int) {
        let before = baseProjectId
        defaultServerId = serverId
        if !picked.contains(.project), projectId == before || projectId.isEmpty { projectId = baseProjectId }
    }

    /// The due date each new task starts with: the day quick add was opened for, or "" for none.
    private var startingDueISO: String {
        guard let initialDueDate else { return "" }
        let day = DueDates.allDayISO(for: initialDueDate)
        return quickAddDefaults.dueTime?.applyingToDeadline(day) ?? day
    }

    // MARK: Editing

    /// Follows an edit of the line. True when Return was typed on a task that can be added: a multi-line field inserts a
    /// newline instead of submitting, so it is taken back out here.
    func lineEdited(from old: String, to new: String) -> Bool {
        if new.contains("\n") {
            line = new.replacingOccurrences(of: "\n", with: "")
            return canSubmit
        }
        if skipNextFollow {
            skipNextFollow = false
        } else {
            follow(from: old, to: new)
        }
        return false
    }

    /// Keeps the pickers in step with what the typed line parses to, except fields set by hand.
    private func follow(from old: String, to new: String) {
        let options = parseOptions
        let before = parseQuickAddTask(old, options: options)
        let after = parseQuickAddTask(new, options: options)
        if !picked.contains(.priority) {
            priority = followParsed(priority, before: before.priority, after: after.priority, empty: 0)
        }
        if !picked.contains(.due) {
            dueISO = followParsed(dueISO, before: before.dueDate, after: after.dueDate, empty: startingDueISO)
        }
        labelTitles = followParsedLabels(labelTitles, before: before.labelTitles, after: after.labelTitles)
        if !picked.contains(.project) {
            let beforeProject = before.projectTitle.flatMap { findProject(titled: $0, in: projects)?.localId }
            let afterProject = after.projectTitle.flatMap { findProject(titled: $0, in: projects)?.localId }
            projectId = followParsed(projectId, before: beforeProject, after: afterProject, empty: baseProjectId)
        }
    }

    /// Relative reminders follow the due date, so they go when it does. A task that gains a due date gets the account's
    /// default reminders, as in Vikunja-web, unless reminders were already chosen. They are worked out again when the
    /// date moves, as ones already past are left out.
    func dueChanged(from old: String, to new: String) {
        let untouched = reminders == quickAddDefaults.reminders(forDue: old)
        if new.isEmpty { reminders.removeAll { $0.needsDueDate } }
        if untouched, !new.isEmpty { reminders = quickAddDefaults.reminders(forDue: new) }
    }

    /// A date chosen with the picker ("" for no date) wins over a typed one.
    func setDue(_ iso: String) {
        dueISO = iso
        picked.insert(.due)
    }

    /// The project and priority as pickers set them, so the typed line stops changing them.
    var pickedProjectId: String {
        get { projectId }
        set { projectId = newValue; picked.insert(.project) }
    }

    var pickedPriority: Int {
        get { priority }
        set { priority = newValue; picked.insert(.priority) }
    }

    /// Keeps the typed subtask and clears the field for the next. False for an empty one, which ends the list.
    func addSubtaskLine() -> Bool {
        let title = subtaskLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { addingSubtask = false; return false }
        withMotion(.snappy) { subtasks.append(title) }
        subtaskLine = ""
        return true
    }
}

// MARK: Adding

extension QuickAddModel {
    /// Return in the task name.
    func returnPressed(in store: CriaStore) -> Outcome {
        if multiple { return queueCurrent() ? .next : .stay }
        return queue.isEmpty ? submit(to: store) : submitAll(to: store)
    }

    func send(to store: CriaStore) -> Outcome {
        multiple || !queue.isEmpty ? submitAll(to: store) : submit(to: store)
    }

    private func submit(to store: CriaStore) -> Outcome {
        guard let item = buildItem() else { return .stay }
        do {
            _ = try save(item, to: store)
            return finish(added: "Added ‘\(item.input.title)’")
        } catch {
            errorMessage = ErrorMessage.text(for: error)
            return .stay
        }
    }

    /// Queues what is typed, then adds every queued task. Each leaves the queue once it is saved, so after a failure
    /// only what is left stays and send can be pressed again without making duplicates.
    private func submitAll(to store: CriaStore) -> Outcome {
        let queued = canSubmit && queueCurrent()
        guard !queue.isEmpty, queued || !canSubmit else { return .stay }
        var count = 0
        do {
            for entry in queue {
                count += try save(entry.item, to: store)
                queue.removeAll { $0.id == entry.id }
            }
            return finish(added: "Added \(Ramble.taskCount(count))")
        } catch {
            errorMessage = (count > 0 ? "Added \(Ramble.taskCount(count)). " : "") + ErrorMessage.text(for: error)
            return queued ? .next : .stay
        }
    }

    /// How many tasks were created. Typed subtask lines are read the way the task name is.
    private func save(_ item: QuickAddBatchItem, to store: CriaStore) throws -> Int {
        let options = parseOptions
        let created = try store.persistQuickAddItem(item) { parseQuickAddTask($0, options: options) }
        if !item.reminders.isEmpty { Task { await NotificationPermission.askForReminder() } }
        return created.count
    }

    private func finish(added message: String) -> Outcome {
        guard addAnother else { discardDraft(); return .close }
        startNext()
        addedTitle = message
        return .next
    }

    /// Adds the typed task to the list and clears the form for the next one. False when it cannot be added yet.
    private func queueCurrent() -> Bool {
        guard canSubmit, let item = buildItem() else { return false }
        withMotion(.snappy) { queue.append(QueuedQuickAdd(item: item)) }
        startNext()
        return true
    }

    /// The typed task with everything set for it, or nil (with the reason shown) when it has nowhere to go.
    private func buildItem() -> QuickAddBatchItem? {
        let result = parsed
        // A due date picked by hand wins over the one a typed time range or duration came with.
        let typedSpan = !(picked.contains(.due) && result.startDate != nil)
        let fields = QuickAddFields(
            dueDate: dueISO.isEmpty ? nil : dueISO, priority: priority,
            repeatAfter: result.repeatAfter, repeatMode: result.repeatMode,
            startDate: startISO.isEmpty ? (typedSpan ? result.startDate : nil) : startISO,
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
        if !description.isEmpty {
            input.description = Ramble.notesToHtml(description).replacingOccurrences(of: "\n", with: "<br>")
        }
        return QuickAddBatchItem(
            input: input, labelTitles: labelTitles, assigneeUsernames: result.assigneeUsernames,
            reminders: reminders + result.reminders, subtaskTitles: subtasks + [subtaskLine]
        )
    }

    /// Clears the form for the next task, keeping the project.
    private func startNext() {
        // Only a change of the line is followed, so an empty one must not leave this set for the next edit.
        skipNextFollow = !line.isEmpty
        line = ""
        priority = 0
        dueISO = startingDueISO
        startISO = ""
        labelTitles = []
        // Set here too: the due date may not change, and then nothing else brings the default ones back.
        reminders = quickAddDefaults.reminders(forDue: startingDueISO)
        picked.subtract([.due, .priority])
        errorMessage = nil
        note = ""
        subtasks = []
        subtaskLine = ""
        addingSubtask = false
    }

    /// Throws away what is typed and queued.
    func clear() {
        queue = []
        startNext()
    }
}

// MARK: Draft

extension QuickAddModel {
    /// Something typed or queued that closing would throw away.
    var hasUnsavedInput: Bool { !draft.isEmpty }

    var draft: QuickAddDraft {
        var draft = QuickAddDraft()
        draft.line = line
        draft.note = note
        draft.subtasks = subtasks
        draft.subtaskLine = subtaskLine
        draft.dueISO = dueISO
        draft.whenISO = startISO
        draft.priority = priority
        draft.labelTitles = labelTitles
        draft.reminders = reminders
        draft.pickedProjectId = picked.contains(.project) ? projectId : nil
        draft.queue = queue.map(\.item)
        return draft
    }

    /// Called as the draft changes, because neither quitting the Mac app nor iOS ending a suspended app tells a view
    /// first. Text that came with a link is not stored: it would replace the draft.
    func storeDraft(_ draft: QuickAddDraft) {
        if draftIsLive { draft.save(to: defaults) }
    }

    /// The text was added, or the user chose to lose it. Nothing is stored after this: the sheet is closing.
    func discardDraft() {
        if draftIsLive { QuickAddDraft.clear(in: defaults) }
        draftIsLive = false
    }

    /// Puts back what was left last time, over the day and project this sheet was opened with where it has its own.
    private func restoreDraft() {
        guard initialLine.isEmpty, !draftIsLive else { return }
        draftIsLive = true
        guard let draft = QuickAddDraft.load(from: defaults) else { return }
        // The values below already include what the typed line sets.
        skipNextFollow = !draft.line.isEmpty
        line = draft.line
        note = draft.note
        subtasks = draft.subtasks
        subtaskLine = draft.subtaskLine
        addingSubtask = !draft.subtaskLine.isEmpty
        startISO = draft.whenISO
        priority = draft.priority
        labelTitles = draft.labelTitles
        reminders = draft.reminders
        if !draft.dueISO.isEmpty { dueISO = draft.dueISO }
        // A task whose project has gone from this device cannot be added.
        queue = draft.queue.filter { item in projects.contains { $0.localId == item.input.projectLocalId } }
            .map { QueuedQuickAdd(item: $0) }
        let typed = parseQuickAddTask(draft.line, options: parseOptions).projectTitle
            .flatMap { findProject(titled: $0, in: projects)?.localId }
        if let project = draft.pickedProjectId, projects.contains(where: { $0.localId == project }) {
            projectId = project
            picked.insert(.project)
        } else if let typed {
            projectId = typed
        }
    }
}
