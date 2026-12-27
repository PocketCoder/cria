import CriaKit
import SwiftUI

/// One column: a quiet header with the count and menu, the cards, then the add row straight after the last card.
/// The column is as tall as its content and scrolls only when that is taller than the screen. A filter-mode column
/// is read-only: no dragging, no add row, no menu.
struct KanbanColumnView: View {
    #if os(macOS)
    // The Mac design: the card radius (v2), padding 8, the window's hover fill, a 1.5pt primary ring while dragged over.
    private static let radius: CGFloat = Theme.cardRadius
    private static let padding: CGFloat = 8
    private static let dropOpacity = 1.0
    private static let dropWidth: CGFloat = 1.5
    /// Design system v2: no tray behind the cards; the column only tints while a card is dragged over it.
    private var columnFill: Color { .clear }
    /// The 30pt header with the name in SF 13 Semibold and the count in `l3`, and the 30pt Add task row.
    static let headerHeight: CGFloat = 30
    private static let addRowHeight: CGFloat = 30
    static let titleFont = Font.system(size: 13, weight: .semibold)
    static let countColour = MacTheme.label3
    #else
    private static let radius: CGFloat = Theme.cardRadius
    private static let padding: CGFloat = 12
    private static let dropOpacity = 0.6
    private static let dropWidth: CGFloat = 2
    /// Design system v2: no tray behind the cards; the column only tints while a card is dragged over it.
    private var columnFill: Color { .clear }
    static let headerHeight: CGFloat = 32
    private static let addRowHeight: CGFloat = 40
    static let titleFont = Theme.rowSubtitle.weight(.semibold)
    static let countColour = Color(.mutedForeground)
    #endif

    let services: AppServices
    let view: ViewRecord
    let column: KanbanColumn
    /// Every column of the board, for the cards' "Move to" menu.
    let columns: [KanbanColumn]
    /// The cards to draw: the column's own tasks, less the board filter's and less subtasks listed inside their
    /// parent's card. The count and limit still use `column.tasks`.
    let cards: [KanbanCardPlan]
    /// Cards whose subtasks are open (on the Mac: closed), for the whole board.
    @Binding var expanded: Set<String>
    /// Labels by task local id.
    let labels: [String: [LabelRecord]]
    /// Parent titles and subtask progress by task local id.
    var subtaskInfo = KanbanSubtaskInfo()
    /// Assignees by task local id, for the cards' avatars.
    var assignees: [String: [AssigneeRecord]] = [:]
    let readOnly: Bool
    /// The card being dragged, wherever it came from, so its own place shows no landing slot.
    var draggedId: String?
    /// Shown as a narrow strip, remembered per view by the board. `onToggleCollapse` flips it.
    var collapsed = false
    var onToggleCollapse: () -> Void = {}
    /// Told which card of this column is picked up.
    var onDragStart: (String) -> Void = { _ in }
    /// Told when a card was dropped back on itself, so the drag is over with nothing to save.
    var onDragEnd: () -> Void = {}
    let onDrop: (String, String?) -> Void
    /// Moves a card to the end of another column (the "Move to" menu).
    let onMoveTo: (String, KanbanColumn) -> Void
    let onEdit: () -> Void
    let onSetRole: (KanbanBucketRole) -> Void
    /// Optional so a row shown inside a sheet (no shell environment) still deletes, without the Undo toast.
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @State private var draft = ""
    @State private var adding = false
    @FocusState private var addFocused: Bool
    @State private var failure: String?
    /// Which drop target a dragged card is over: the column itself or one of its cards (a card sits inside the column,
    /// and SwiftUI tells only the innermost target).
    @State private var overColumn = false
    @State private var overCards: Set<String> = []
    #if os(macOS)
    @State private var confirmingDelete = false
    #endif

    var body: some View {
        if collapsed {
            // A card dropped on the strip goes to the end of this column, as on an open one.
            KanbanCollapsedStrip(title: column.bucket.title, count: column.tasks.count, onExpand: onToggleCollapse)
                .overlay {
                    if overColumn {
                        RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                            .strokeBorder(Color(.primary).opacity(Self.dropOpacity), lineWidth: Self.dropWidth)
                    }
                }
                .animation(.easeOut(duration: 0.12), value: overColumn)
                .modifier(KanbanDropTarget(enabled: !readOnly, onTargetChange: { overColumn = $0 }, action: { taskId in
                    overColumn = false
                    onDrop(taskId, nil)
                    return true
                }))
        } else {
            expandedBody
        }
    }

    private var expandedBody: some View {
        // Each task's column, built once per update rather than scanned for every card.
        var homes: [String: KanbanColumn] = [:]
        for home in columns { for task in home.tasks { homes[task.localId] = home } }
        return ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 8) {
                header
                // Lazy, so a long column builds only the cards on screen.
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(cards) { plan in
                        slottedCard(plan, homes: homes)
                    }
                    if overColumn && overCards.isEmpty { dropSlot }
                }
                if !readOnly { addRow }
            }
            .padding(Self.padding)
            .background(columnFill, in: RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
            .animation(.easeOut(duration: 0.12), value: overColumn)
            .animation(.easeOut(duration: 0.12), value: overCards)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        // The whole height takes drops, not just the cards, so a short column is still easy to drop on.
        .contentShape(Rectangle())
        .modifier(KanbanDropTarget(enabled: !readOnly, onTargetChange: { overColumn = $0 }, action: { taskId in
            overColumn = false
            onDrop(taskId, nil)
            return true
        }))
        .errorHaptic(failure)
        .alert("Could not save", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
        #if os(macOS)
        .confirmationDialog(
            "Delete \"\(column.bucket.title)\"?", isPresented: $confirmingDelete, titleVisibility: .visible
        ) {
            Button("Delete column", role: .destructive) { deleteColumn() }
        }
        #endif
    }

    /// Design v2: a dashed slot above a card shows that the dragged one lands there. The slot and the card are one drop
    /// target: with the slot outside it, the card slid out from under the finger as the slot appeared, and the two
    /// took turns.
    @ViewBuilder private func slottedCard(_ plan: KanbanCardPlan, homes: [String: KanbanColumn]) -> some View {
        let taskLocalId = plan.task.localId
        VStack(alignment: .leading, spacing: 8) {
            if overCards.contains(taskLocalId) && draggedId != taskLocalId { dropSlot }
            card(plan, homes: homes)
        }
        .modifier(KanbanDropTarget(enabled: !readOnly, onTargetChange: { over in
            if over { overCards.insert(taskLocalId) } else { overCards.remove(taskLocalId) }
        }, action: { movedId in
            overCards.remove(taskLocalId)
            guard movedId != taskLocalId else {
                onDragEnd()
                return false
            }
            onDrop(movedId, taskLocalId)
            return true
        }))
    }

    @ViewBuilder private func card(_ plan: KanbanCardPlan, homes: [String: KanbanColumn]) -> some View {
        let task = plan.task
        let open = Binding(
            get: { expanded.contains(task.localId) != Self.subtasksOpenByDefault },
            set: { setExpanded(task.localId, $0 != Self.subtasksOpenByDefault) }
        )
        if readOnly {
            KanbanCardView(
                services: services, task: task, labels: labels[task.localId] ?? [],
                assignees: assignees[task.localId] ?? [],
                subtasks: plan.subtasks,
                parentTitle: plan.parentTitle ?? subtaskInfo.parentTitles[task.localId],
                parentId: subtaskInfo.parentIds[task.localId], parentColumn: parentColumn(of: task.localId, homes: homes),
                progress: subtaskInfo.progress[task.localId],
                subtaskPointers: pointers(for: plan, homes: homes), isExpanded: open
            )
        } else {
            KanbanCardView(
                services: services, task: task, labels: labels[task.localId] ?? [],
                assignees: assignees[task.localId] ?? [],
                moveTargets: columns.filter { $0.bucket.localId != column.bucket.localId },
                onMove: { target in onMoveTo(task.localId, target) },
                onDelete: { delete(task) },
                onSubtask: { place($0) },
                subtasks: plan.subtasks,
                parentTitle: plan.parentTitle ?? subtaskInfo.parentTitles[task.localId],
                parentId: subtaskInfo.parentIds[task.localId], parentColumn: parentColumn(of: task.localId, homes: homes),
                progress: subtaskInfo.progress[task.localId],
                subtaskPointers: pointers(for: plan, homes: homes), isExpanded: open
            )
            // onDrag (not draggable) so the board hears the drag begin and puts up its page-turning edges. The preview
            // is the card lifted with a slight tilt.
            .onDrag {
                onDragStart(task.localId)
                return NSItemProvider(object: KanbanPayload.make(task.localId) as NSString)
            } preview: {
                KanbanDragPreview(title: task.title)
            }
        }
    }

    private func setExpanded(_ taskId: String, _ open: Bool) {
        if open {
            _ = expanded.insert(taskId)
        } else {
            _ = expanded.remove(taskId)
        }
    }

    /// A button until tapped: a text field there took a dragged card as text ("cria-task:…") instead of letting the
    /// column take the drop.
    @ViewBuilder private var addRow: some View {
        if adding {
            HStack(spacing: 8) {
                Image(systemName: "plus").foregroundStyle(Color(.primary)).accessibilityHidden(true)
                TextField("Add task", text: $draft)
                    .font(Theme.rowSubtitle)
                    .submitLabel(.done)
                    .focused($addFocused)
                    .onSubmit { addTask() }
                    .onChange(of: addFocused) { _, focused in
                        if !focused && draft.trimmingCharacters(in: .whitespaces).isEmpty { adding = false }
                    }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: Self.addRowHeight)
        } else if Self.marksEmptyColumns && cards.isEmpty {
            emptyDropArea
        } else {
            Button {
                adding = true
                addFocused = true
            } label: {
                Label("Add task", systemImage: "plus")
                    .font(Theme.rowSubtitle)
                    .foregroundStyle(Color(.primary))
                    .frame(maxWidth: .infinity, minHeight: Self.addRowHeight, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .macPointer()
            .padding(.horizontal, 12)
        }
    }

    /// Where a dragged card will land: a dashed outline in the accent.
    private var dropSlot: some View {
        RoundedRectangle(cornerRadius: KanbanCardView.radius, style: .continuous)
            .fill(Color(.primary).opacity(0.08))
            .strokeBorder(Color(.primary), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            .frame(height: 46)
            .accessibilityHidden(true)
    }

    /// The Mac marks an empty column as a place to put things: a dashed outline (dashes mean "add something") with
    /// "Add or drag a task" in grey. iOS keeps its Add task row.
    #if os(macOS)
    private static let marksEmptyColumns = true
    #else
    private static let marksEmptyColumns = false
    #endif

    private var emptyDropArea: some View {
        Button {
            adding = true
            addFocused = true
        } label: {
            Label("Add or drag a task", systemImage: "plus")
                .font(Theme.rowSubtitle)
                .foregroundStyle(Color(.mutedForeground))
                .frame(maxWidth: .infinity, minHeight: 64)
                .background {
                    RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                        .strokeBorder(Color(.mutedForeground).opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
    }
}

// MARK: Actions

extension KanbanColumnView {
    /// Deletes straight away; the Undo toast takes it back.
    private func delete(_ task: TaskRecord) {
        do {
            if let undo {
                try undo.deleteTask(localId: task.localId, title: task.title)
            } else {
                try services.store.deleteTask(localId: task.localId)
            }
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }

    /// Puts a subtask added from a card's menu in this column, where it lists inside its parent's card. A full column
    /// leaves it where the server files new tasks, as does a typed `+project`.
    private func place(_ subtask: TaskRecord) {
        guard !column.atLimit, subtask.projectLocalId == view.projectLocalId else { return }
        do {
            try services.store.setTaskBucket(
                taskLocalId: subtask.localId, viewLocalId: view.localId, bucketLocalId: column.bucket.localId
            )
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }

    private func addTask() {
        let title = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        draft = ""
        guard !title.isEmpty else { return }
        // A full column takes no more cards (the drag path enforces the same limit).
        guard !column.atLimit else {
            failure = "This column has reached its limit."
            draft = title
            return
        }
        do {
            // Read as quick add reads it: "Cake tomorrow *buy !2" gets its date, label and priority.
            let task = try services.store.createTask(parsed: parseQuickAddLine(title), projectLocalId: view.projectLocalId)
            // A typed +project sent it to another project, which this board's columns do not hold.
            guard task.projectLocalId == view.projectLocalId else { return }
            try services.store.setTaskBucket(
                taskLocalId: task.localId, viewLocalId: view.localId, bucketLocalId: column.bucket.localId
            )
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }
}

#if os(macOS)
// MARK: Mac column menu

extension KanbanColumnView {
    /// Rename column…, Set limit…, Mark as done column, Delete column. Rename and the limit are the edit sheet's
    /// fields; the done role is stored by server id, so an unsynced column cannot take it.
    @ViewBuilder func macColumnMenu(isDone: Bool) -> some View {
        Button("Rename column…", systemImage: "pencil") { onEdit() }
        Button("Set limit…", systemImage: "number") { onEdit() }
        Toggle(isOn: Binding(get: { isDone }, set: { _ in onSetRole(.done) })) {
            Label("Mark as done column", systemImage: "checkmark.circle")
        }
        .disabled(column.bucket.serverId == nil)
        Divider()
        // The server refuses to delete the last column of a board.
        Button("Delete column", systemImage: "trash", role: .destructive) { confirmingDelete = true }
            .disabled(columns.count < 2)
    }

    private func deleteColumn() {
        guard columns.count > 1 else { return }
        do {
            try services.store.deleteBucket(localId: column.bucket.localId)
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }
}
#endif

// MARK: Family cards

extension KanbanColumnView {
    /// A parent's subtasks that are not listed in its card, as pointer rows naming the column each sits in (nil when
    /// it is not on this board).
    private func pointers(for plan: KanbanCardPlan, homes: [String: KanbanColumn]) -> [KanbanSubtaskPointer] {
        guard let kids = subtaskInfo.subtasks[plan.task.localId] else { return [] }
        let listed = Set(plan.subtasks.map(\.id))
        return kids.filter { !listed.contains($0.localId) }.map { kid in
            KanbanSubtaskPointer(task: kid, column: homes[kid.localId]?.bucket.title)
        }
    }

    /// The column a task's parent sits in, when it is on this board and not in this column.
    private func parentColumn(of taskId: String, homes: [String: KanbanColumn]) -> String? {
        guard let parentId = subtaskInfo.parentIds[taskId] else { return nil }
        let home = homes[parentId]
        return home?.bucket.localId == column.bucket.localId ? nil : home?.bucket.title
    }

    /// The Mac shows a card's subtasks until it is closed (`expanded` then holds the closed ones); iOS keeps them
    /// folded until opened.
    #if os(macOS)
    private static let subtasksOpenByDefault = true
    #else
    private static let subtasksOpenByDefault = false
    #endif
}
