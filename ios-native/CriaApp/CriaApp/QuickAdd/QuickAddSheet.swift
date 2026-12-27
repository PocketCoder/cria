import CriaKit
import SwiftUI

/// Quick add: one line of text with Quick Add Magic, a live preview, and pickers that stay in step with the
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
    @AppStorage("cria.quickAddMagicMode") private var modeRaw = QuickAddMagicMode.default.rawValue
    @State var line = ""
    @State var projects: [ProjectRecord] = []
    @State var projectId = ""
    /// The server's default (inbox) project: the remembered one at once, then the server's when it answers.
    @State var defaultServerId: Int?
    @State var priority = 0
    @State var dueISO = ""
    /// The When (start) date picked with its chip; "" for none.
    @State var whenISO = ""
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
    /// Height of the field, chips and hint, so the sheet hugs them above the keyboard.
    @State var contentHeight: CGFloat = 260
    /// Bumped to put the caret in the task name (a UIKit field on iOS, so not driven by `focused`).
    @State var titleFocusRequest = 0
    /// Multiple mode: Return queues the task and send adds every queued one. Remembered on this device.
    @AppStorage("cria.quickAddMultiple") var multiple = false
    @State var queue: [QueuedQuickAdd] = []
    /// Subtasks typed for the task being added, created under it.
    @State var subtasks: [String] = []
    @State var subtaskLine = ""
    @State var addingSubtask = false
    /// Every label title, for the Mac panel's Labels menu. Loaded off the body.
    @State var allLabelTitles: [String] = []

    var mode: QuickAddMagicMode { QuickAddMagicMode(rawValue: modeRaw) ?? .default }
    var parsed: QuickAddResult {
        parseQuickAddTask(
            line, mode: mode, detectDates: preferences.custom.detectDates, defaultDueTime: defaultDueTime,
            expanded: preferences.custom.expandedQuickAdd
        )
    }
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
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fitContent($0) }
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
            if new.isEmpty { reminders.removeAll { $0.needsDueDate } }
            // Settings > General > Default reminders (Vikunja-web's quick_add_default_reminders): a task that gains a
            // due date gets them, as in Vikunja-web, unless reminders were already chosen. They show in the chip.
            if old.isEmpty, !new.isEmpty, reminders.isEmpty { reminders = QuickAddDefaults.current().reminders }
        }
        .sheet(item: $pickerSheet, onDismiss: { focusTitle() }, content: { which in
            QuickAddPickerSheetView(
                which: which, services: services, dueISO: dueISO, labelTitles: $labelTitles, reminders: $reminders,
                onDue: { setDue($0) }, whenISO: whenISO, onWhen: { whenISO = $0 }
            )
        })
        // One fitted height only: with a taller detent available, iOS moves the sheet up to it as soon as the
        // keyboard opens, which left a screen of empty space above the keyboard.
        .presentationDetents([fittedDetent])
        // Solid, so nothing behind the sheet (the + button's glow, list rows) shows through the glass. The card
        // fill, as the open task card wears, so the sheet reads as a card lifted off the canvas.
        .presentationBackground(Color(.cell))
        // Queued tasks would be lost to a swipe down; send adds them, Clear throws them away.
        .interactiveDismissDisabled(!queue.isEmpty)
        .task { await aiStatus.refresh() }
        .task { await adoptServerDefault() }
    }

    @ViewBuilder private var form: some View {
        #if os(macOS)
        if onClose != nil { panelForm } else { sheetForm }
        #else
        sheetForm
        #endif
    }

    private var sheetForm: some View {
        VStack(alignment: .leading, spacing: Self.rowSpacing) {
            sheetHeader
            if !queue.isEmpty { QuickAddQueueList(queue: $queue) }
            #if canImport(UIKit)
            QuickAddTitleField(
                text: $line, tokens: parsed.tokens, overridden: picked, returnKey: multiple ? .next : .done,
                focusRequest: titleFocusRequest, onReturn: returnPressed
            )
            #else
            TextField("Task name", text: $line, axis: .vertical)
                .font(.title3.weight(.semibold))
                .focused($focused, equals: .title)
                .submitLabel(multiple ? .next : .done)
                .onSubmit(returnPressed)
            #endif
            // A reminder of the typed syntax, in the user's Quick Add Magic mode, until they start typing.
            if line.isEmpty, let hint = syntaxHint {
                Text(hint).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
            if multiple && queue.isEmpty {
                Text("Return adds it to the list; send adds them all.").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
            // Notes in the reading face, as on the open task card.
            TextField("Notes", text: $note, axis: .vertical)
                .font(ReadingType.body)
                .foregroundStyle(Color(.foreground).opacity(0.85))
                .lineLimit(1...4)
                .focused($focused, equals: .description)
            subtaskSection
            #if !canImport(UIKit)
            // On iOS the tokens are pills in the task name itself.
            if !line.isEmpty && parsedSomething {
                Text(QuickAddPreview.highlighted(parsed, overridden: picked)).font(Theme.caption)
            }
            #endif
            pickers
            addedLine
            if let errorMessage {
                Text(errorMessage).foregroundStyle(Color(.destructive)).font(Theme.caption)
            }
            Rectangle().fill(Color(.border)).frame(height: 1).padding(.horizontal, -Self.sideMargin)
            bottomBar
        }
        .padding(.horizontal, Self.sideMargin)
        .padding(.top, 22)
        .padding(.bottom, 12)
        #if os(macOS)
        // Bare fields, as in the desktop app: no grey box per field and no focus ring round the one being typed in.
        .textFieldStyle(.plain)
        .focusEffectDisabled()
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

    #if os(macOS)
    private static let rowSpacing: CGFloat = 10
    private static let sideMargin: CGFloat = 16
    #else
    /// Room between the name, description, chips and bottom bar, so the touch sheet does not feel crowded.
    private static let rowSpacing: CGFloat = 14
    private static let sideMargin: CGFloat = 20
    #endif

    /// The grabber above the content.
    private static let navigationBarAllowance: CGFloat = 16

    private var fittedDetent: PresentationDetent { .height(contentHeight + Self.navigationBarAllowance) }

    /// Follows the content as chips, the preview and a longer description come and go.
    private func fitContent(_ height: CGFloat) {
        guard height > 0, abs(height - contentHeight) > 1 else { return }
        contentHeight = height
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

    private func load() {
        projects = ProjectTree.visible((try? services.store.projects()) ?? [])
        // Offline the server read never answers, so start on the remembered default (Inbox), not the first project.
        if defaultServerId == nil, let remembered = services.rememberedDefaultProjectLocalId() {
            defaultServerId = projects.first { $0.localId == remembered }?.serverId
        }
        projectId = baseProjectId
        if line.isEmpty { line = initialLine }
        if dueISO.isEmpty, let initialDueDate {
            let day = DueDates.allDayISO(for: initialDueDate)
            dueISO = defaultDueTime?.applying(to: day) ?? day
        }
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
        let detect = preferences.custom.detectDates
        let expanded = preferences.custom.expandedQuickAdd
        let before = parseQuickAddTask(old, mode: mode, detectDates: detect, defaultDueTime: defaultDueTime, expanded: expanded)
        let after = parseQuickAddTask(new, mode: mode, detectDates: detect, defaultDueTime: defaultDueTime, expanded: expanded)
        if !picked.contains(.priority) {
            priority = followParsed(priority, before: before.priority, after: after.priority, empty: 0)
        }
        if !picked.contains(.due) {
            dueISO = followParsed(dueISO, before: before.dueDate, after: after.dueDate, empty: "")
        }
        labelTitles = followParsedLabels(labelTitles, before: before.labelTitles, after: after.labelTitles)
        if !picked.contains(.project) {
            let beforeProject = before.projectTitle.flatMap { findProject(titled: $0, in: projects)?.localId }
            let afterProject = after.projectTitle.flatMap { findProject(titled: $0, in: projects)?.localId }
            projectId = followParsed(projectId, before: beforeProject, after: afterProject, empty: baseProjectId)
        }
    }
}

extension QuickAddSheet {
    /// Project on the left; Ramble and send on the right, as in Todoist's add sheet.
    private var bottomBar: some View {
        HStack(spacing: 12) {
            Menu {
                Picker("Project", selection: projectPick) {
                    ForEach(projects, id: \.localId) { Text($0.title).tag($0.localId) }
                }
            } label: {
                let chip = resolveProjectChip(parsedProjectTitle: typedProjectTitle, projects: projects, projectLocalId: projectId)
                CriaChip(text: chip.title ?? "Project", systemImage: "tray", tint: Color(.foreground))
                    .environment(\.criaChipSize, .large)
            }
            .macChipMenu()
            .accessibilityLabel("Project")
            Spacer(minLength: 8)
            multipleToggle
            if onRamble != nil, aiStatus.isOfferable {
                Button { requestHandOff(.ramble) } label: {
                    Image(systemName: "waveform")
                        .font(.body.weight(.semibold))
                        .frame(width: Theme.roundButton, height: Theme.roundButton)
                        .foregroundStyle(Color(.primary))
                        .background(Color(.primarySoft), in: Circle())
                }
                .buttonStyle(.plain)
                .macPointer()
                .disabled(aiStatus.notReadyMessage != nil)
                .accessibilityLabel("Ramble")
            }
            Button(action: sendPressed) {
                Image(systemName: "arrow.up")
                    .font(.body.weight(.bold))
                    .frame(width: Theme.roundButton, height: Theme.roundButton)
                    .foregroundStyle(Color(.primaryForeground))
                    .background(canSend ? Color(.primary) : Color(.mutedForeground).opacity(0.4), in: Circle())
            }
            .buttonStyle(.plain)
            .macPointer()
            .disabled(!canSend)
            .accessibilityLabel(sendLabel)
        }
    }

    #if os(macOS)
    private static let chipSpacing: CGFloat = 6
    #else
    private static let chipSpacing: CGFloat = 8
    #endif

    /// One row of compact chips, in the order Settings > Customise > Quick Add sets. Ones left out sit in the •••
    /// menu.
    var pickers: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Self.chipSpacing) {
                #if !os(macOS)
                QuickAddWhenChip(whenISO: whenISO, showsLabel: preferences.custom.quickAddShowsLabels) { pickerSheet = .when }
                #endif
                ForEach(preferences.custom.quickAddActions) { chip($0) }
                parsedChips
                moreMenu
            }
            .padding(.vertical, 2)
        }
        #if !os(macOS)
        .environment(\.criaChipSize, .large)
        // Run to the sheet's edges when scrolled, so the row is not clipped at the margin.
        .contentMargins(.horizontal, Self.sideMargin, for: .scrollContent)
        .padding(.horizontal, -Self.sideMargin)
        #endif
    }

    @ViewBuilder
    private func chip(_ action: QuickAddAction) -> some View {
        let showsLabels = preferences.custom.quickAddShowsLabels
        switch action {
        case .date:
            QuickAddDateChip(dueISO: dueISO, showsLabel: showsLabels) { pickerSheet = .date }
        case .priority:
            Menu {
                Picker("Priority", selection: priorityPick) {
                    ForEach(0...5, id: \.self) { Text($0 == 0 ? "No priority" : "Priority \($0)").tag($0) }
                }
            } label: {
                // Quiet until set, like every v2 chip; set ones take the colour.
                CriaChip(
                    text: priority == 0 ? (showsLabels ? "Priority" : "") : "P\(priority)",
                    systemImage: priority == 0 ? "exclamationmark" : "exclamationmark.2",
                    tint: priority == 0 ? Color(.mutedForeground) : Color(.warningText)
                )
            }
            .macChipMenu()
            .accessibilityLabel("Priority")
        case .reminders:
            QuickAddReminderMenu(
                reminders: $reminders, hasDueDate: !dueISO.isEmpty, showsLabel: showsLabels, onCustom: { pickerSheet = .reminder },
                unsetTint: Color(.mutedForeground), setTint: Color(.primary)
            )
        case .labels:
            Button { pickerSheet = .labels } label: {
                CriaChip(
                    text: labelTitles.isEmpty ? (showsLabels ? "Labels" : "") : labelTitles.joined(separator: ", "),
                    systemImage: "tag", tint: labelTitles.isEmpty ? Color(.mutedForeground) : Color(.info)
                )
            }
            .buttonStyle(.plain)
            .macPointer()
            .accessibilityLabel("Labels")
        }
    }
}
