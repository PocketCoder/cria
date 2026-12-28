#if os(iOS)
import CriaKit
import SwiftUI

/// The open card's subtasks: each with its own ring, then "Add subtask", which turns into a field in place. While the
/// card is open the list leaves these rows out (`TaskListNesting.underOpenCard`), so none shows twice.
struct InlineSubtasks: View {
    let services: AppServices
    let parentLocalId: String
    /// How many the list row counted, to hold their space until the first read and stop the card jumping.
    let expected: Int
    let onFailure: (String) -> Void
    @State private var live: LiveValue<[TaskRecord]>
    @State private var adding = false
    @State private var title = ""
    @FocusState private var typing: Bool
    /// Return also drops the keyboard for a moment, so leaving the field only counts once it has stayed left.
    @State private var closing: Task<Void, Never>?
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @Environment(NavigationModel.self) private var navigation: NavigationModel?
    @Environment(\.inlineTaskState) private var inline
    @Environment(\.dynamicTypeSize) private var typeSize

    init(services: AppServices, parentLocalId: String, expected: Int, onFailure: @escaping (String) -> Void) {
        self.services = services
        self.parentLocalId = parentLocalId
        self.expected = expected
        self.onFailure = onFailure
        let store = services.store, id = parentLocalId
        _live = State(initialValue: LiveValue(initial: []) {
            observeStore(store, kinds: [.tasks]) { reading in
                let ids = try reading.relations(forTask: id).filter { $0.kind == "subtask" }.compactMap(\.otherTaskLocalId)
                let tasks = try reading.tasks(localIds: ids)
                return ids.compactMap { tasks[$0] }
            }
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if live.hasLoaded {
                ForEach(live.value, id: \.localId) { subtask in row(subtask) }
            } else {
                Color.clear.frame(height: CGFloat(expected) * Theme.touchTarget)
            }
            if adding { field } else { addButton }
            Rectangle().fill(Color(.border)).frame(height: 1)
                .padding(.leading, Theme.checkTarget - TaskListNesting.indent)
                .accessibilityHidden(true)
        }
        // In line with the subtasks of a closed row; the 44pt rows bring their own space.
        .padding(.leading, TaskListNesting.indent)
        .padding(.top, -6)
        .task { await live.run() }
        // Add subtask from the row's press-and-hold menu. The menu takes the keyboard as it closes, so wait for it.
        .task(id: inline?.addingSubtaskTo) {
            guard inline?.addingSubtaskTo == parentLocalId else { return }
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            adding = true
            inline?.addingSubtaskTo = nil
        }
        .modifier(SaveBeforeLeaving(save: { create() }))
    }

    private func row(_ subtask: TaskRecord) -> some View {
        HStack(spacing: Theme.checkGap) {
            PriorityCheck(priority: subtask.priority, isDone: subtask.done, size: Theme.subtaskCheckSize) { toggle(subtask) }
            Button { open(subtask) } label: {
                Text(subtask.title)
                    .font(Theme.rowTitle)
                    .strikethrough(subtask.done)
                    .foregroundStyle(subtask.done ? Color(.mutedForeground) : Color(.foreground))
                    .lineLimit(typeSize.isAccessibilitySize ? 4 : 1)
                    .frame(maxWidth: .infinity, minHeight: Theme.touchTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        // One VoiceOver stop, as a list row is: a double tap opens it and the ring is an action.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(subtask.title), subtask, \(subtask.done ? "done" : "not done")")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open(subtask) }
        .accessibilityAction(named: subtask.done ? "Mark not done" : "Complete") { _ = toggle(subtask) }
    }

    private var addButton: some View {
        Button { adding = true } label: {
            HStack(spacing: Theme.checkGap) {
                SubtaskPlusRing()
                Text("Add subtask").font(Theme.rowTitle)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color(.primary))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var field: some View {
        HStack(spacing: Theme.checkGap) {
            SubtaskPlusRing().foregroundStyle(Color(.primary))
            TextField("New subtask", text: $title)
                .textFieldStyle(.plain)
                .font(Theme.rowTitle)
                .tint(Color(.primary))
                .frame(minHeight: Theme.touchTarget)
                .focused($typing)
                .submitLabel(.next)
                .onAppear { typing = true }
                .onSubmit(submit)
                .onChange(of: typing) { _, focused in
                    if focused { closing?.cancel() } else { closeSoon() }
                }
        }
    }

    private func open(_ subtask: TaskRecord) {
        navigation?.state.push(.task(subtask.localId))
    }

    private func toggle(_ subtask: TaskRecord) -> Bool {
        do {
            try undo.updateTask(services, localId: subtask.localId, patch: TaskPatch(done: !subtask.done))
            return true
        } catch {
            onFailure(ErrorMessage.text(for: error))
            return false
        }
    }

    /// Return adds the subtask and keeps the field for the next one; on an empty field it is finished with.
    private func submit() {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            adding = false
            return
        }
        create()
        Task { @MainActor in typing = true }
    }

    private func closeSoon() {
        closing?.cancel()
        closing = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled, !typing, create() else { return }
            adding = false
        }
    }

    /// Saves what is typed, read as quick add reads it ("Icing tomorrow !2"). False, with the text kept, when it failed.
    @discardableResult
    private func create() -> Bool {
        let line = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return true }
        do {
            try services.store.createSubtask(parentLocalId: parentLocalId, parsed: parseQuickAddLine(line))
            title = ""
            return true
        } catch {
            onFailure(ErrorMessage.text(for: error))
            return false
        }
    }
}
#endif
