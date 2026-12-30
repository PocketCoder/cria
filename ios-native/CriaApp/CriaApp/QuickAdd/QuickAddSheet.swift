import CriaKit
import SwiftUI

/// Quick add: one line of text with Quick Add Magic, and pickers that stay in step with the
/// parsed tokens (`followParsed`) until one is set by hand, after which the picker wins. Creates the task through the
/// store, so it is saved locally at once. "Add another" keeps the sheet (and project) for the next task.
struct QuickAddSheet: View {
    let services: AppServices
    let contextProjectId: String?
    /// Text to start with, e.g. from a `cria://add?title=` link.
    var initialLine = ""
    /// Day to start with as the due date, e.g. from "Nothing planned" on Upcoming.
    var initialDueDate: Date?
    /// Hand off to the Ramble or photo sheet. The parent dismisses this sheet and presents the other.
    var onRamble: (() -> Void)?
    var onPhoto: (() -> Void)?
    #if os(macOS)
    /// Set when the sheet is hosted in the Mac quick-add panel, which has no sheet to dismiss: closes the panel.
    var onClose: (() -> Void)?
    #endif
    @Environment(\.dismiss) var dismiss
    @Environment(\.preferences) var preferences
    @Environment(\.dateDisplay) var dateDisplay
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("cria.quickAddMagicMode") private var modeRaw = QuickAddMagicMode.default.rawValue
    @State var line = ""
    @State var projects: [ProjectRecord] = []
    @State var projectId = ""
    /// The server's default (inbox) project: the remembered one at once, then the server's when it answers.
    @State var defaultServerId: Int?
    @State var priority = 0
    @State var dueISO = ""
    /// The When (start) date picked with its chip; "" for none.
    @State var startISO = ""
    @State var labelTitles: [String] = []
    @State var reminders: [QuickAddReminder] = []
    /// Fields set with a picker: the typed line no longer changes them.
    @State var picked: Set<QuickAddField> = []
    @State var pickerSheet: QuickAddPickerSheet?
    /// Ramble or the photo sheet, waiting for the user to agree to lose what is here.
    @State var pendingHandOff: QuickAddHandOff?
    @State var addAnother = false
    @State var addedTitle: String?
    /// Clearing the line after "Add another" must not take the project back out with the typed `+project`.
    @State var skipNextFollow = false
    @State var errorMessage: String?
    /// What is typed is stored as it changes: from the restore on appearing until it is added or discarded.
    @State var draftIsLive = false
    @FocusState var focused: QuickAddFocus?
    /// Plain-text description, saved as a paragraph.
    @State var note = ""
    #if !os(macOS)
    /// Heights of the fields and of the bar below them, so the sheet hugs them above the keyboard.
    @State var fieldsHeight: CGFloat = 150
    @State var barHeight: CGFloat = 56
    #endif
    /// Bumped to put the caret in the task name (a UIKit field on iOS, so not driven by `focused`).
    @State var titleFocusRequest = 0
    /// Multiple mode: Return queues the task and send adds every queued one. Remembered on this device.
    @AppStorage("cria.quickAddMultiple") var multiple = false
    @State var queue: [QueuedQuickAdd] = []
    /// Subtasks typed for the task being added, created under it.
    @State var subtasks: [String] = []
    @State var subtaskLine = ""
    @State var addingSubtask = false
    /// Every label, for the chips' colours and the Mac panel's Labels menu. Loaded off the body.
    @State var allLabels: [LabelRecord] = []

    var mode: QuickAddMagicMode { QuickAddMagicMode(rawValue: modeRaw) ?? .default }
    var parseOptions: QuickAddOptions {
        let custom = preferences.custom
        return QuickAddOptions(
            mode: mode, detectDates: custom.detectDates, defaultDueTime: defaultDueTime, expanded: custom.expandedQuickAdd
        )
    }
    var parsed: QuickAddResult { parseQuickAddTask(line, options: parseOptions) }
    /// The account's default due time (Vikunja-web's `default_due_time`), kept in UserDefaults by Settings.
    private var defaultDueTime: DefaultDueTime? { QuickAddDefaults.current().dueTime }
    /// The typed `+project`, unless a project was picked over it.
    var typedProjectTitle: String? { picked.contains(.project) ? nil : parsed.projectTitle }
    var aiStatus: AIStatus { AIStatus.shared }

    var baseProjectId: String {
        pickFallbackProjectId(projects: projects, selectedLocalId: contextProjectId, defaultServerProjectId: defaultServerId) ?? ""
    }

    var body: some View {
        form
        .modifier(QuickAddDiscardAlert(pending: $pendingHandOff, queued: queue.count, onDiscard: handOff))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .presentationDragIndicator(.visible)
        .onAppear(perform: load)
        .onChange(of: draft) { _, latest in storeDraft(latest) }
        .onChange(of: line) { old, new in
            // A multi-line field inserts a newline on Return instead of calling onSubmit: strip it and submit.
            if new.contains("\n") {
                line = new.replacingOccurrences(of: "\n", with: "")
                if canSubmit { returnPressed() }
            } else if skipNextFollow {
                skipNextFollow = false
            } else {
                lineChanged(from: old, to: new)
            }
        }
        // Relative reminders follow the due date, so they go when it does.
        .onChange(of: dueISO) { old, new in
            let defaults = QuickAddDefaults.current()
            let untouched = reminders == defaults.reminders(forDue: old)
            if new.isEmpty { reminders.removeAll { $0.needsDueDate } }
            // Settings > New tasks > Reminders (Vikunja-web's quick_add_default_reminders): a task that gains a
            // due date gets them, as in Vikunja-web, unless reminders were already chosen. They show in the chip. Worked
            // out again when the date moves, as ones already past are left out.
            if untouched, !new.isEmpty { reminders = defaults.reminders(forDue: new) }
        }
        .sheet(item: $pickerSheet, onDismiss: { focusTitle() }, content: { which in
            QuickAddPickerSheetView(
                which: which, services: services, dueISO: dueISO, labelTitles: $labelTitles, reminders: $reminders,
                onDue: { setDue($0) }, startISO: startISO, onStart: { startISO = $0 }
            )
        })
        #if !os(macOS)
        // One fitted height only: with a taller detent available, iOS moves the sheet up to it as soon as the
        // keyboard opens, which left a screen of empty space above the keyboard.
        .presentationDetents([.height(fieldsHeight + barHeight)])
        #endif
        // Solid, so nothing behind the sheet (the + button's glow, list rows) shows through the glass. The card
        // fill, as the open task card wears, so the sheet reads as a card lifted off the canvas.
        .presentationBackground(Color(.cell))
        // Queued tasks would be lost to a swipe down; send adds them, Clear throws them away.
        .interactiveDismissDisabled(!queue.isEmpty)
        .task { await aiStatus.refresh() }
        .task { await adoptServerDefault() }
    }

    private var form: some View {
        #if os(macOS)
        panelForm
        #else
        cardForm
        #endif
    }

    /// Closes the Mac panel when hosted in one, else dismisses the sheet.
    func closeSheet() {
        #if os(macOS)
        if let onClose {
            onClose()
            return
        }
        #endif
        dismiss()
    }

    /// True when the typed line holds Quick Add Magic tokens, so the preview is worth showing.
    var parsedSomething: Bool {
        parsed.title != line.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canSubmit: Bool {
        canSubmitQuickAdd(title: parsed.title, projectTitle: typedProjectTitle, projectLocalId: projectId.isEmpty ? nil : projectId)
    }

    /// Picker bindings that mark their field as set by hand, so the typed line stops changing it.
    var projectPick: Binding<String> {
        Binding(get: { projectId }, set: { projectId = $0; picked.insert(.project) })
    }

    var priorityPick: Binding<Int> {
        Binding(get: { priority }, set: { priority = $0; picked.insert(.priority) })
    }

    /// Starts on the server's default project, unless the user or a parsed `+project` has already picked another.
    private func adoptServerDefault() async {
        guard let serverId = await services.defaultProjectServerId() else { return }
        let before = baseProjectId
        defaultServerId = serverId
        if !picked.contains(.project), projectId == before || projectId.isEmpty { projectId = baseProjectId }
    }

    /// The deadline each new task starts with: the day quick add was opened for, or "" for none.
    var startingDueISO: String {
        guard let initialDueDate else { return "" }
        let day = DueDates.allDayISO(for: initialDueDate)
        return defaultDueTime?.applyingToDeadline(day) ?? day
    }

    private func load() {
        allLabels = (try? services.store.labels()) ?? []
        projects = ProjectTree.visible((try? services.store.projects()) ?? [])
        // Offline the server read never answers, so start on the remembered default (Inbox), not the first project.
        if defaultServerId == nil, let remembered = services.rememberedDefaultProjectLocalId() {
            defaultServerId = projects.first { $0.localId == remembered }?.serverId
        }
        projectId = baseProjectId
        if line.isEmpty { line = initialLine }
        if dueISO.isEmpty { dueISO = startingDueISO }
        restoreDraft()
        focusTitle()
    }

    /// A date chosen with the picker ("" for no date) wins over a typed one.
    func setDue(_ iso: String) {
        dueISO = iso
        picked.insert(.due)
    }

    /// Keeps the pickers in step with what the typed line parses to, except fields set by hand.
    private func lineChanged(from old: String, to new: String) {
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
}
