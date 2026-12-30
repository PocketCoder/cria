import CriaKit
import SwiftUI

private let kindTitles: [String: String] = [
    "subtask": "Subtask", "parenttask": "Parent task", "related": "Related", "blocking": "Blocking",
    "blocked": "Blocked by", "duplicates": "Duplicates", "duplicateof": "Duplicate of", "precedes": "Precedes",
    "follows": "Follows", "copiedfrom": "Copied from", "copiedto": "Copied to"
]

/// Subtasks, parent and other relations of a task. Add and remove write through the store and queue the server call.
/// A related task that exists locally opens on tap, as in the web client. Subtasks come first, each with its own
/// done toggle, and "Add subtask" creates one in place.
struct RelationsSection: View {
    let services: AppServices
    let taskLocalId: String
    let relations: [RelationRecord]
    let state: TaskDetailPresentation
    @State private var addingSubtask = false
    @State private var subtaskTitle = ""
    @State private var subtaskError: String?
    /// Set on the Mac: a related task replaces the one in the task panel rather than pushing inside it.
    @Environment(\.taskOpener) private var openTask
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    /// Completions per subtask row, so only the row that was completed plays the haptic.
    @State private var completions: [String: Int] = [:]
    @FocusState private var subtaskFocused: Bool
    /// A typed subtask is read with Quick Add Magic, with the same settings as quick add.
    @Environment(\.preferences) private var preferences
    @AppStorage("cria.quickAddMagicMode") private var magicModeRaw = QuickAddMagicMode.default.rawValue

    /// The done mark's width, which the add row's ring shares so circles and titles line up.
    private static let markWidth: CGFloat = 28
    #if os(macOS)
    private static let subtaskPrompt = "Subtask, e.g. Book florist friday !2"
    #else
    private static let subtaskPrompt = "New subtask"
    #endif

    var body: some View {
        Section {
            ForEach(ordered, id: \.identity) { relation in
                Group {
                    if let otherId = relation.otherTaskLocalId, let openTask {
                        Button { openTask(otherId) } label: { relationLabel(relation) }
                    } else if let otherId = relation.otherTaskLocalId {
                        NavigationLink(value: Route.task(otherId)) { relationLabel(relation) }
                    } else {
                        relationLabel(relation)
                    }
                }
                .sensoryFeedback(.success, trigger: completions[relation.identity] ?? 0)
                .accessibilityActions {
                    // The tick inside a row that opens the task is not its own VoiceOver stop.
                    if relation.kind == "subtask", relation.otherTaskLocalId != nil {
                        Button(relation.otherDone ? "Mark not done" : "Complete") { toggleSubtask(relation) }
                    }
                }
                .swipeActions {
                    Button("Remove", role: .destructive) {
                        state.attempt { try services.store.removeRelation(taskLocalId: taskLocalId, relation: relation) }
                    }
                }
                .contextMenu { relationMenu(relation) }
                #if os(macOS)
                // A pointer has no press-and-hold: the same menu as a visible button.
                .overlay(alignment: .trailing) {
                    Menu { relationMenu(relation) } label: {
                        Image(systemName: "ellipsis.circle").foregroundStyle(Color(.mutedForeground))
                    }
                    .macChipMenu()
                    .help("Change the type or remove")
                    .accessibilityLabel("Relation options")
                }
                #endif
            }
            if addingSubtask {
                subtaskField
            } else {
                #if os(macOS)
                Button("Add subtask", systemImage: "plus.circle") { addingSubtask = true }
                #else
                Button { addingSubtask = true } label: {
                    HStack {
                        SubtaskPlusRing(target: Self.markWidth)
                        Text("Add subtask")
                    }
                    .foregroundStyle(Color(.primary))
                }
                #endif
            }
            suggestButton
            Button("Add relation", systemImage: "link.badge.plus") { state.addingRelation = true }
        } header: {
            Text("Relations")
        } footer: {
            if !relations.isEmpty {
                #if os(macOS)
                Text("Use a relation's ••• or right-click it to change its type or remove it.")
                #else
                Text("Press and hold a relation to change its type or remove it.")
                #endif
            }
        }
    }

    /// Change the type (Vikunja has no edit, so the store swaps the old relation for a new one) or remove it.
    @ViewBuilder
    private func relationMenu(_ relation: RelationRecord) -> some View {
        if relation.otherTaskLocalId != nil {
            Menu("Change type", systemImage: "arrow.triangle.swap") {
                ForEach(TaskRelationKind.pickable.filter { $0.rawValue != relation.kind }, id: \.self) { kind in
                    Button(kindTitles[kind.rawValue] ?? kind.rawValue) {
                        state.attempt { try services.store.changeRelationKind(taskLocalId: taskLocalId, relation: relation, to: kind) }
                    }
                }
            }
        }
        Button("Remove", systemImage: "trash", role: .destructive) {
            state.attempt { try services.store.removeRelation(taskLocalId: taskLocalId, relation: relation) }
        }
    }

    /// "Suggest subtasks" from the on-device model. Hidden where the device cannot run it; disabled, with the reason,
    /// while Apple Intelligence is off or still getting ready.
    @ViewBuilder
    private var suggestButton: some View {
        if AIStatus.shared.isOfferable {
            // Presented by the screen (TaskDetailSheets), not this lazily created row.
            Button("Suggest subtasks", systemImage: "list.bullet.indent") {
                state.existingSubtasks = relations.filter { $0.kind == "subtask" }.map(\.otherTitle)
                state.suggestingSubtasks = true
            }
            .disabled(AIStatus.shared.notReadyMessage != nil)
            if let reason = AIStatus.shared.notReadyMessage {
                Text(reason).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
        }
    }

    /// Subtasks first, then the other kinds in the store's order.
    private var ordered: [RelationRecord] {
        relations.filter { $0.kind == "subtask" } + relations.filter { $0.kind != "subtask" }
    }

    @ViewBuilder
    private var subtaskField: some View {
        HStack {
            #if os(macOS)
            Image(systemName: "circle").foregroundStyle(Color(.mutedForeground))
                .accessibilityHidden(true)
            #else
            SubtaskPlusRing(target: Self.markWidth).foregroundStyle(Color(.primary))
            #endif
            CriaTextField(Self.subtaskPrompt, text: $subtaskTitle)
                .focused($subtaskFocused)
                .submitLabel(.next)
                .onAppear { subtaskFocused = true }
                .onSubmit(createSubtask)
                // The separator starts under the text, not under the trailing button.
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
            // Saves what was typed, then closes; it used to throw the title away.
            Button("Done") { finishSubtaskField() }
                .buttonStyle(.borderless)
                .macPointer()
        }
        if let subtaskError {
            Text(subtaskError).font(Theme.caption).foregroundStyle(Color(.destructive))
        }
    }

    /// Creates the subtask and keeps the field open for the next one. Return on an empty field closes it.
    private func createSubtask() {
        let title = subtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            closeSubtaskField()
            return
        }
        do {
            try services.store.createSubtask(parentLocalId: taskLocalId, parsed: parsedSubtask(title))
            subtaskTitle = ""
            subtaskError = nil
        } catch {
            subtaskError = "Could not add the subtask: \(ErrorMessage.text(for: error))"
        }
        // Return ends editing; take the focus back for the next title.
        Task { @MainActor in subtaskFocused = true }
    }

    /// The typed line as quick add reads it: date, priority, labels, assignees, reminders and `+project`.
    private func parsedSubtask(_ line: String) -> QuickAddResult {
        parseQuickAddTask(
            line,
            options: QuickAddOptions(
                mode: QuickAddMagicMode(rawValue: magicModeRaw) ?? .default, detectDates: preferences.custom.detectDates,
                defaultDueTime: QuickAddDefaults.current().dueTime, expanded: preferences.custom.expandedQuickAdd
            )
        )
    }

    private func finishSubtaskField() {
        let title = subtaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty {
            do {
                try services.store.createSubtask(parentLocalId: taskLocalId, parsed: parsedSubtask(title))
            } catch {
                subtaskError = "Could not add the subtask: \(ErrorMessage.text(for: error))"
                return
            }
        }
        closeSubtaskField()
    }

    private func closeSubtaskField() {
        addingSubtask = false
        subtaskTitle = ""
        subtaskError = nil
        subtaskFocused = false
    }

    private func relationLabel(_ relation: RelationRecord) -> some View {
        HStack {
            doneMark(relation)
            VStack(alignment: .leading) {
                Text(relation.otherTitle)
                    .strikethrough(relation.kind == "subtask" && relation.otherDone)
                Text(kindTitles[relation.kind] ?? relation.kind).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
        }
        #if os(macOS)
        // Full width, with room for the ••• overlay: a Mac button label hugs its text, so the menu sat on the title.
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 32)
        .contentShape(Rectangle())
        #endif
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(relation.otherTitle), \(kindTitles[relation.kind] ?? relation.kind)\(relation.otherDone ? ", done" : "")"
        )
    }

    private func toggleSubtask(_ relation: RelationRecord) {
        guard let otherId = relation.otherTaskLocalId else { return }
        if !relation.otherDone { completions[relation.identity, default: 0] += 1 }
        state.attempt { try undo.updateTask(services, localId: otherId, patch: TaskPatch(done: !relation.otherDone)) }
    }

    /// A subtask that exists locally gets a tappable done toggle; anything else only shows its state.
    @ViewBuilder
    private func doneMark(_ relation: RelationRecord) -> some View {
        let symbol = relation.otherDone ? "checkmark.circle.fill" : "circle"
        if relation.kind == "subtask", relation.otherTaskLocalId != nil {
            Button {
                toggleSubtask(relation)
            } label: {
                Image(systemName: symbol)
                    .foregroundStyle(relation.otherDone ? Color(.primary) : Color(.mutedForeground))
                    .frame(minWidth: Self.markWidth, minHeight: Self.markWidth)
                    .criaHitTarget(drawn: Self.markWidth, keepsLayout: true)
            }
            .buttonStyle(.borderless)
            .macPointer()
            .accessibilityLabel(relation.otherDone ? "Mark not done" : "Complete")
        } else {
            Image(systemName: symbol)
                .accessibilityLabel(relation.otherDone ? "Done" : "Not done")
        }
    }
}

extension RelationRecord {
    /// Stable row identity: a kind can repeat, a peer can repeat, the pair cannot.
    var identity: String { "\(kind):\(otherTaskLocalId ?? String(otherTaskServerId ?? 0))" }
}

/// Pick a relation kind and the other task.
struct RelationPickerSheet: View {
    let services: AppServices
    let taskLocalId: String
    @Environment(\.dismiss) private var dismiss
    @State private var kind = TaskRelationKind.subtask
    @State private var search = ""
    @State private var candidates: [TaskRecord] = []
    @State private var projectTitles: [String: String] = [:]
    @State private var failure: String?
    @State private var title = ""

    var body: some View { sheetContent.macSheetFrame() }

    @ViewBuilder private var sheetContent: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Kind", selection: $kind) {
                        ForEach(TaskRelationKind.pickable, id: \.self) { Text(kindTitles[$0.rawValue] ?? $0.rawValue).tag($0) }
                    }
                } footer: {
                    // "Parent task" alone read either way round; say which task ends up where.
                    Text(Self.direction(kind, this: title.isEmpty ? "this task" : "‘\(title)’"))
                }
                ForEach(filtered, id: \.localId) { task in
                    Button { add(task) } label: {
                        VStack(alignment: .leading) {
                            Text(task.title).foregroundStyle(Color(.foreground))
                            if let project = projectTitles[task.projectLocalId] {
                                Text(project).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                }
            }
                .criaSurface()
                .macRowButtons()
            .sheetSearch($search, prompt: "Search", drawer: false)
            .navigationTitle("Add relation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task {
                // Every open task: read off the main thread, as a large account makes this a big read.
                let store = services.store
                let localId = taskLocalId
                projectTitles = Dictionary(
                    ((try? store.projects()) ?? []).map { ($0.localId, $0.title) }, uniquingKeysWith: { first, _ in first }
                )
                let read = await Task.detached(priority: .userInitiated) { () -> (String, [TaskRecord]) in
                    let open = (try? store.tasks(matching: TaskQuery(includeDone: false))) ?? []
                    return ((try? store.task(localId: localId))?.title ?? "", open)
                }.value
                title = read.0
                candidates = read.1
            }
            .failureAlert("Could not add relation", message: $failure)
        }
    }

    /// What the picked task becomes, relative to `this`.
    static func direction(_ kind: TaskRelationKind, this: String) -> String {
        let sentence = directionSentence(kind, this: this)
        return sentence.prefix(1).uppercased() + sentence.dropFirst()
    }

    private static func directionSentence(_ kind: TaskRelationKind, this: String) -> String {
        switch kind {
        case .subtask: "The task you pick becomes a subtask of \(this)."
        case .parenttask: "The task you pick becomes the parent of \(this), and \(this) its subtask."
        case .related: "The task you pick is linked to \(this)."
        case .blocking: "\(this) blocks the task you pick."
        case .blocked: "\(this) is blocked by the task you pick."
        case .duplicates: "\(this) duplicates the task you pick."
        case .duplicateof: "\(this) is a duplicate of the task you pick."
        case .precedes: "\(this) comes before the task you pick."
        case .follows: "\(this) comes after the task you pick."
        case .copiedfrom: "\(this) was copied from the task you pick."
        case .copiedto: "\(this) was copied to the task you pick."
        }
    }

    private func add(_ task: TaskRecord) {
        do {
            try services.store.addRelation(taskLocalId: taskLocalId, otherTaskLocalId: task.localId, kind: kind)
            dismiss()
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }

    private var filtered: [TaskRecord] {
        let needle = search.trimmingCharacters(in: .whitespaces).lowercased()
        return candidates.filter { $0.localId != taskLocalId && (needle.isEmpty || $0.title.lowercased().contains(needle)) }
            .prefix(50).map { $0 }
    }
}
