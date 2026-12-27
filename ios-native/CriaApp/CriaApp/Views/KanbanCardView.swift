import CriaKit
import SwiftUI

/// A compact card: completion ring, title, then small chips for the due date, a high priority and labels, like the
/// rows on Today.
struct KanbanCardView: View {
    @Environment(\.dateDisplay) private var dateDisplay
    @Environment(\.colorScheme) private var colorScheme
    /// Optional so a card shown outside the shell (a preview) still renders; VoiceOver's open action needs it.
    @Environment(NavigationModel.self) private var navigation: NavigationModel?
    /// Set by the Mac shell: a card then selects the task in the detail column instead of pushing it (as task rows do).
    @Environment(\.taskOpener) private var openTask
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    let services: AppServices
    let task: TaskRecord
    var labels: [LabelRecord] = []
    /// Shown as initials in small circles at the end of the chips.
    var assignees: [AssigneeRecord] = []
    /// Columns the card can be moved to without dragging (empty on a read-only board).
    var moveTargets: [KanbanColumn] = []
    var onMove: (KanbanColumn) -> Void = { _ in }
    /// Deletes the card with an Undo toast; nil on a read-only board.
    var onDelete: (() -> Void)?
    /// Told when the card is picked up; nil on a read-only board, whose cards stay put.
    var onDragStart: (() -> Void)?
    /// Told about a subtask added from the card's menu, so the board can put it in this column.
    var onSubtask: (TaskRecord) -> Void = { _ in }
    /// Subtasks in this card's column, listed inside the card instead of as cards of their own.
    var subtasks: [KanbanSubtaskRow] = []
    /// The parent's title when it is on the board in another column: shown as "↳ Parent".
    var parentTitle: String?
    /// The parent's local id, for the Mac card's "↰ Parent" link.
    var parentId: String?
    /// The column the parent sits in when it is not this card's column, named beside the Mac card's parent link.
    var parentColumn: String?
    /// The task's subtask progress, counting every subtask wherever it is.
    var progress: SubtaskProgress?
    /// The subtasks with a card of their own in another column (or off the board), as pointers listed under the
    /// same-column ones when the Mac card's count is opened.
    var subtaskPointers: [KanbanSubtaskPointer] = []
    var isExpanded: Binding<Bool> = .constant(false)
    @State private var quickRequest: TaskQuickRequest?
    @State private var failure: String?

    #if os(macOS)
    /// Design v2 board: cards take the card radius.
    static let radius: CGFloat = Theme.cardRadius
    // The Mac card: padding 10, a 16pt ring and an SF 13/17 title.
    private static let ringSize: CGFloat = 16
    private static let padding: CGFloat = 10
    private static let titleFont = Font.system(size: 13, weight: .medium)
    private static let titleLeading: CGFloat = 1
    /// The task open in the inspector, for the selected card's ring.
    @Environment(\.openTaskState) private var openTaskState
    /// Comment counts the board read from the server; a task with no entry shows none.
    @Environment(\.commentCounts) private var commentCounts
    #else
    /// Inside the 22pt column with 12pt padding, a little over the control radius keeps the corners concentric.
    static let radius: CGFloat = Theme.controlRadius + 2
    private static let ringSize: CGFloat = 20
    private static let padding: CGFloat = 12
    private static let titleFont = Theme.rowSubtitle.weight(.medium)
    private static let titleLeading: CGFloat = 0
    private static let ringTop = Theme.cardRingTop
    #endif

    #if os(macOS)
    private static let headerAlignment = VerticalAlignment.rowTitleMid
    #else
    private static let headerAlignment = VerticalAlignment.top
    #endif

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if task.coverAttachmentServerId != nil {
                openLink { KanbanCoverView(services: services, task: task, radius: Self.radius) }.buttonStyle(.plain)
            }
            header
            if !subtasks.isEmpty {
                // The Mac card's subtask count opens the list, so the list draws no count of its own there.
                KanbanSubtaskList(subtasks: subtasks, isExpanded: isExpanded, showsHeader: !Self.isMac, onToggle: toggleDone)
            }
            #if os(macOS)
            if isExpanded.wrappedValue && !subtaskPointers.isEmpty {
                KanbanSubtaskPointerList(pointers: subtaskPointers)
            }
            #endif
        }
        #if os(macOS)
        // Design system v2: a flat card, white (or #212128) with a hairline border and no shadow, and a 2pt primary
        // ring when open.
        .background(MacTheme.card, in: RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        .overlay {
            let selected = openTaskState?.id == task.localId
            RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
                .strokeBorder(selected ? Color(.primary) : Color(.border), lineWidth: selected ? 2 : 1)
        }
        // One hand cursor for the card, in place of one hover tracker per button in it.
        .macPointerArea()
        #else
        // Design system v2: a flat card with a hairline border.
        .background(Color(.cell), in: RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Self.radius, style: .continuous).strokeBorder(Color(.border), lineWidth: 1)
        }
        #endif
        .contentShape(.dragPreview, RoundedRectangle(cornerRadius: Self.radius, style: .continuous))
        // Drag inside, menu outside, on the same view: with the drag further out than the menu, iOS opened the menu and
        // the card never moved. Press and hold opens the menu, and moving from there drags the card.
        .modifier(KanbanCardDrag(task: task, onStart: onDragStart))
        .contextMenu {
            TaskQuickActions(
                services: services, target: TaskQuickTarget(task), columns: moveTargets, onMove: onMove, onDelete: onDelete,
                onRequest: { quickRequest = $0 }
            )
        }
        .modifier(TaskQuickPrompts(
            services: services, target: TaskQuickTarget(task), request: $quickRequest, onSubtask: onSubtask
        ))
        .errorHaptic(failure)
        .failureAlert(message: $failure)
    }

    /// Ticks or unticks the card's task or one of its subtasks. False when the change was refused (an archived
    /// project, say), and the alert says why.
    private func toggleDone(_ target: TaskRecord) -> Bool {
        do {
            try undo.updateTask(services, localId: target.localId, patch: TaskPatch(done: !target.done))
            return true
        } catch {
            failure = ErrorMessage.text(for: error)
            return false
        }
    }

    @ViewBuilder private func openLink<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if let openTask {
            Button { openTask(task.localId) } label: { content() }
        } else {
            NavigationLink(value: Route.task(task.localId)) { content() }
        }
    }

    /// The ring, title and chips. One VoiceOver element per card: activating opens the task, and the ring, columns
    /// and delete are actions. The subtask disclosure below it stays a separate element.
    private var header: some View {
        HStack(alignment: Self.headerAlignment, spacing: Theme.checkGap) {
            PriorityCheck(priority: task.priority, isDone: task.done, size: Self.ringSize) {
                toggleDone(task)
            }
            // The 44pt touch target makes the margin on iOS; the Mac's smaller target needs it set.
            .padding(.leading, Theme.cardRingInset)
            #if os(macOS)
            // Centred on the title's first line, whatever the ring's hit area and the card's padding.
            .alignmentGuide(.rowTitleMid) { $0[VerticalAlignment.center] }
            #else
            .padding(.top, Self.ringTop)
            #endif
            #if os(macOS)
            macBody
            #else
            openLink {
                VStack(alignment: .leading, spacing: 6) {
                    Text(task.title)
                        .font(Self.titleFont)
                        .lineSpacing(Self.titleLeading)
                        .strikethrough(task.done && Self.strikesDone)
                        .foregroundStyle(task.done ? Color(.mutedForeground) : Color(.foreground))
                        .multilineTextAlignment(.leading)
                        .lineLimit(4)
                    if let parentTitle {
                        Text("Subtask of ‘\(parentTitle)’")
                            .font(Theme.caption)
                            .foregroundStyle(Color(.mutedForeground))
                            .lineLimit(1)
                    }
                    if hasChips || elsewhereProgress != nil {
                        ChipFlowLayout { chips }
                    }
                }
                .padding(.vertical, Self.padding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            #endif
            if task.isUnread { UnreadDot().padding(.top, Self.padding + 5) }
        }
        .padding(.trailing, Self.padding)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
        .accessibilityValue(task.done ? "Done" : "")
        .accessibilityAddTraits(.isButton)
        // The Mac opens cards through `taskOpener` and has no navigation stack, so pressing must go the same way.
        .accessibilityAction {
            if let openTask { openTask(task.localId) } else { navigation?.state.push(.task(task.localId)) }
        }
        // Dragging is not available to VoiceOver, so each column is also an action on the card.
        .accessibilityActions {
            Button(task.done ? "Mark not done" : "Mark done") {
                _ = toggleDone(task)
            }
            ForEach(moveTargets, id: \.bucket.localId) { target in
                Button("Move to \(target.bucket.title)") { onMove(target) }
            }
            if !subtaskPointers.isEmpty || !subtasks.isEmpty {
                Button(isExpanded.wrappedValue ? "Hide subtasks" : "Show subtasks") { isExpanded.wrappedValue.toggle() }
            }
            Button("Add subtask") { quickRequest = .subtask }
            if let onDelete {
                Button("Delete") { onDelete() }
            }
        }
    }

    /// Title, then the chips in reading order.
    private var spokenLabel: String {
        var parts = [task.title]
        if task.isUnread { parts.append("unread") }
        if let parentTitle { parts.append("subtask of \(parentTitle)") }
        if showsWhen, let start = task.startDate { parts.append("when \(DueDates.label(start, now: Date(), display: dateDisplay))") }
        if let progress = elsewhereProgress { parts.append("\(progress.done) of \(progress.total) subtasks done") }
        if showsDue, let due = task.dueDate {
            let label = DueDates.label(due, now: Date(), display: dateDisplay)
            parts.append(DueDates.isOverdue(due, now: Date()) ? "overdue, \(label)" : "due \(label)")
            if task.repeatAfter > 0 { parts.append("repeats") }
        }
        if showsPriority, let name = TableCells.priorityName(task.priority) { parts.append("\(name) priority") }
        if !labels.isEmpty { parts.append("labels " + labels.map(\.title).joined(separator: ", ")) }
        if !assignees.isEmpty { parts.append("assigned to " + assignees.map(AssigneesSection.name).joined(separator: ", ")) }
        return parts.joined(separator: ", ")
    }

    /// Priority shows as a chip from High up; lower ones are already the ring's colour.
    /// A done card's title is struck through on iOS; the Mac greys it with the filled ring alone, which reads calmer
    /// in a column of done cards.
    #if os(macOS)
    private static let isMac = true
    private static let strikesDone = false
    #else
    private static let isMac = false
    private static let strikesDone = true
    #endif

    private var showsPriority: Bool { task.priority >= 3 && !task.done }
    private var showsDue: Bool { task.dueDate != nil && !task.done }
    private var showsWhen: Bool { task.startDate != nil && !task.done }
    private var hasChips: Bool { showsWhen || showsDue || showsPriority || !labels.isEmpty || !assignees.isEmpty }
    /// The iOS card's subtask count, shown only when some subtasks have their own card in another column (or are
    /// off the board): the in-card list already counts the rest. It covers every subtask, wherever it is.
    private var elsewhereProgress: SubtaskProgress? { subtaskPointers.isEmpty || Self.isMac ? nil : progress }

    @ViewBuilder private var chips: some View {
        if let progress = elsewhereProgress {
            CriaChip(text: "\(progress.done)/\(progress.total)", systemImage: "checklist", tint: Color(.mutedForeground))
        }
        if showsWhen, let start = task.startDate {
            CriaChip(
                text: DueDates.label(start, now: Date(), display: dateDisplay),
                systemImage: TaskSymbol.when, tint: Color(.warningText)
            )
        }
        if showsDue, let due = task.dueDate {
            CriaChip(
                text: DueDates.label(due, now: Date(), display: dateDisplay),
                systemImage: task.repeatAfter > 0 ? "repeat" : "flag",
                tint: DueDates.isDeadlinePressing(due, now: Date()) ? Color(.destructive) : Color(.mutedForeground)
            )
        }
        if showsPriority, let name = TableCells.priorityName(task.priority) {
            CriaChip(
                text: name, systemImage: TaskSymbol.priority,
                tint: ThemeToken.priority(task.priority).map { Color($0) } ?? Color(.mutedForeground)
            )
        }
        ForEach(labels.prefix(2), id: \.localId) { label in
            CriaChip(
                text: label.title, systemImage: "tag",
                tint: LegibleTint.chip(label.hexColor, scheme: colorScheme) ?? Color(.info)
            )
        }
        if labels.count > 2 {
            CriaChip(text: "+\(labels.count - 2)", tint: Color(.mutedForeground))
        }
        if !assignees.isEmpty { KanbanAvatars(assignees: assignees) }
    }
}

#if os(macOS)
// MARK: The Mac card

extension KanbanCardView {
    /// The Mac card's text column: the parent link, the title (which opens the card) and the signal line. The line
    /// sits outside the title's button so its subtask count can be a button of its own.
    private var macBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let parentTitle {
                Button {
                    if let parentId { openTask?(parentId) }
                } label: {
                    Label(parentColumn.map { "\(parentTitle) · \($0)" } ?? parentTitle, systemImage: "arrow.turn.up.left")
                        .font(.system(size: 12))
                        .foregroundStyle(MacTheme.label2)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .macPointer()
                .help("Open the parent task")
            }
            openLink {
                Text(task.title)
                    .font(Self.titleFont)
                    .lineSpacing(Self.titleLeading)
                    .foregroundStyle(task.done ? Color(.mutedForeground) : Color(.foreground))
                    .multilineTextAlignment(.leading)
                    .lineLimit(4)
                    // The middle of the first line: a cap height above its baseline, halved, for SF 13.
                    .alignmentGuide(.rowTitleMid) { $0[.firstTextBaseline] - 4.5 }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .macPointer()
            // Command-click toggles done instead of opening the card (a plain click still opens it).
            .highPriorityGesture(TapGesture().modifiers(.command).onEnded {
                _ = toggleDone(task)
            })
            let notes = hasNotes
            if macHasSignals(hasNotes: notes) {
                ChipFlowLayout(spacing: 10) { macSignals(hasNotes: notes) }
                    .contentShape(Rectangle())
                    .onTapGesture { openTask?(task.localId) }
            }
        }
        .padding(.vertical, Self.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The count covers every subtask: those listed in the card and those with a card elsewhere.
    private var macProgress: SubtaskProgress? { progress }
    private var hasNotes: Bool { MacSignal.hasNotes(task.description) }
    private var commentCount: Int { task.serverId.flatMap { commentCounts[$0] } ?? 0 }
    private func macHasSignals(hasNotes: Bool) -> Bool {
        macProgress != nil || hasChips || task.repeatAfter > 0 || hasNotes || commentCount > 0
    }

    @ViewBuilder private var whenSignal: some View {
        if showsWhen, let start = task.startDate {
            MacSignal(
                systemImage: TaskSymbol.when, text: DueDates.label(start, now: Date(), display: dateDisplay),
                tint: MacTheme.marigold
            )
        }
    }

    /// The Mac card's line: the same quiet glyphs as a Mac row (`MacSignal`), in the same order.
    @ViewBuilder private func macSignals(hasNotes: Bool) -> some View {
        Group {
            if let progress = macProgress {
                if subtaskPointers.isEmpty && subtasks.isEmpty {
                    MacSignal.subtasks(done: progress.done, total: progress.total)
                } else {
                    // Opens the subtasks: same-column ones with ticks, then pointers to the cards elsewhere.
                    Button {
                        withMotion(.snappy(duration: 0.2)) { isExpanded.wrappedValue.toggle() }
                    } label: {
                        HStack(spacing: 3) {
                            MacSignal.subtasks(done: progress.done, total: progress.total)
                            Image(systemName: "chevron.right")
                                .font(.system(size: 8, weight: .semibold))
                                .foregroundStyle(MacTheme.label2)
                                .rotationEffect(.degrees(isExpanded.wrappedValue ? 90 : 0))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .macPointer()
                    .help(isExpanded.wrappedValue ? "Hide subtasks" : "Show subtasks")
                }
            }
            whenSignal
            if showsDue, let due = task.dueDate {
                MacSignal(
                    systemImage: "flag", text: DueDates.label(due, now: Date(), display: dateDisplay),
                    tint: DueDates.isDeadlinePressing(due, now: Date()) ? MacTheme.coral : MacTheme.label2
                )
            }
            if task.repeatAfter > 0 { MacSignal(systemImage: "repeat", spoken: "Repeats") }
            if showsPriority, let name = TableCells.priorityName(task.priority) {
                MacSignal(
                    systemImage: TaskSymbol.priority, text: name,
                    tint: ThemeToken.priority(task.priority).map { Color($0) } ?? MacTheme.label2
                )
            }
            if commentCount > 0 {
                MacSignal(
                    systemImage: "bubble.left", text: "\(commentCount)",
                    spoken: commentCount == 1 ? "1 comment" : "\(commentCount) comments"
                )
            }
            if hasNotes { MacSignal(systemImage: "text.alignleft", spoken: "Has notes") }
            ForEach(labels.prefix(2), id: \.localId) { label in MacLabelTag(label: label) }
            if labels.count > 2 { MacSignal(systemImage: "tag", text: "+\(labels.count - 2)") }
            if !assignees.isEmpty { KanbanAvatars(assignees: assignees) }
        }
        .font(.system(size: 12))
    }
}
#endif
