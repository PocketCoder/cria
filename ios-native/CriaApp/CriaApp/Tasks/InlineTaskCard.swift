import CriaKit
import Observation
import SwiftUI

/// Design system v2: a task opens in place, as a card in its list, on iOS and the Mac alike. One card is open at a
/// time per shell; a list row reads this to know whether it is the open one.
@MainActor @Observable
final class InlineTaskState {
    var id: String?
    /// Where the open card is on screen, and whose card that is, for closing on a tap outside it.
    @ObservationIgnored var cardFrame: CGRect = .zero
    @ObservationIgnored var cardId: String?

    /// Opens the row, or closes it when it is already the open one.
    func toggle(_ localId: String) {
        id = id == localId ? nil : localId
    }

    /// A tap at `point` (global coordinates) outside the open card closes it. A tap on another row may open that one
    /// first; then the card is no longer the open one and this leaves it be.
    func tapped(at point: CGPoint) {
        guard let open = id, open == cardId, !cardFrame.contains(point) else { return }
        withMotion(.snappy(duration: 0.25)) { id = nil }
    }
}

/// Closes the open task card when the list is tapped anywhere outside it.
struct CloseInlineCardOnOutsideTap: ViewModifier {
    @Environment(\.inlineTaskState) private var inline

    func body(content: Content) -> some View {
        if let inline {
            content.simultaneousGesture(
                SpatialTapGesture(coordinateSpace: .global).onEnded { inline.tapped(at: $0.location) }
            )
        } else {
            content
        }
    }
}

private struct InlineTaskStateKey: EnvironmentKey {
    static var defaultValue: InlineTaskState? { nil }
}

extension EnvironmentValues {
    /// Set by both shells. Nil (a row inside a sheet) keeps the old behaviour: the row pushes or opens the task.
    var inlineTaskState: InlineTaskState? {
        get { self[InlineTaskStateKey.self] }
        set { self[InlineTaskStateKey.self] = newValue }
    }
}

/// The open card: the ring and an editable title at the top (the chevron closes it), the notes in the reading face, the
/// When, Deadline and label chips, and a bar of quick fields. Each field opens on its own (a popover on the Mac, a
/// sheet on iPhone); every other field is in All details (⌘I), the full task screen. Esc closes it on the Mac
/// (`MacShellView`).
struct InlineTaskCard: View {
    let services: AppServices
    let item: TaskListItem
    var showProject = false
    var tree = TaskRowTree()
    var completing = false
    let onToggleDone: () -> Void
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @Environment(\.inlineTaskState) private var inline
    /// The Mac's floating inspector; nil on iOS, where All details pushes the task screen.
    @Environment(\.taskOpener) private var openTask
    @Environment(NavigationModel.self) private var navigation: NavigationModel?
    @Environment(\.dateDisplay) private var dateDisplay
    @State private var editing: DateField?
    @State private var failure: String?
    /// The labels or people editor, the same one the table's cells open.
    @State private var cellEdit: TableCellEdit?
    /// The title as typed; saved on Return or when the field loses focus.
    @State private var title = ""
    @FocusState private var titleFocused: Bool

    private enum DateField: String, Identifiable {
        case when, deadline
        var id: String { rawValue }
    }

    private var task: TaskRecord { item.task }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if let summary = item.summary {
                Text(summary)
                    .font(ReadingType.body)
                    .foregroundStyle(Color(.foreground).opacity(0.85))
                    .lineLimit(6)
                    .padding(.leading, Self.contentInset)
            }
            chips.padding(.leading, Self.contentInset)
            TaskTimeTotals(services: services, task: task).padding(.leading, Self.contentInset)
            InlineActivityRow(services: services, taskLocalId: task.localId, onAllDetails: onAllDetails) { failure = $0 }
                .padding(.leading, Self.contentInset)
            fieldBar.padding(.leading, Self.contentInset)
        }
        // Opening the card shows the comment count and composer, so it counts as reading the task.
        .task(id: task.localId) { services.markTaskRead(localId: task.localId) }
        // The header sits exactly where the list row put its ring and title, so opening the card does not move the
        // title: the top and leading padding are the row's own.
        .padding(.top, Self.rowTop)
        .padding(.leading, Self.rowLeading)
        .padding(.trailing, Self.padding)
        .padding(.bottom, Self.padding - 2)
        .background(Self.fill, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).strokeBorder(Color(.border), lineWidth: 1)
        }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }, action: { frame in
            inline?.cardFrame = frame
            inline?.cardId = task.localId
        })
        .popover(item: $editing) { field in dateSheet(field) }
        .errorHaptic(failure)
        .alert("Could not save", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
    }

    /// The ring completes the task, the title edits in place, and only the chevron closes the card (or a tap outside
    /// it, or on its row in the list).
    private var header: some View {
        HStack(alignment: Self.headerAlignment, spacing: Self.headerGap) {
            PriorityCheck(priority: task.priority, isDone: task.done || completing, action: onToggleDone)
                #if os(macOS)
                // As in the Mac row: the 24pt target overhangs the 18pt title line without adding height.
                .padding(.vertical, -3)
                #endif
            TextField("Title", text: $title)
                .textFieldStyle(.plain)
                .font(Self.titleFont)
                #if os(macOS)
                .frame(minHeight: 18)
                .alignmentGuide(.rowTitleMid) { $0[VerticalAlignment.center] }
                #else
                .padding(.top, Theme.rowTitleTop)
                #endif
                .strikethrough(task.done || completing)
                .foregroundStyle(task.done || completing ? Color(.mutedForeground) : Color(.foreground))
                .focused($titleFocused)
                .submitLabel(.done)
                .onSubmit(commitTitle)
                .onChange(of: titleFocused) { _, focused in if !focused { commitTitle() } }
                .onChange(of: task.title, initial: true) { _, latest in if !titleFocused { title = latest } }
                .accessibilityLabel("Task title")
            Button(action: onClose) {
                Image(systemName: "chevron.up")
                    .font(Theme.chip)
                    .foregroundStyle(Color(.mutedForeground))
                    .frame(width: Self.iconTarget, height: Self.iconTarget)
                    .touchExpanded(horizontal: 4, vertical: 4)
                    #if os(macOS)
                    .padding(.vertical, -4)
                    .alignmentGuide(.rowTitleMid) { $0[VerticalAlignment.center] }
                    #endif
            }
            .buttonStyle(.plain)
            .macPointer()
            .accessibilityLabel("Close task")
        }
    }

    private func commitTitle() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            title = task.title
            return
        }
        guard trimmed != task.title else { return }
        save(TaskPatch(title: trimmed))
    }

    #if os(macOS)
    private static let padding: CGFloat = 14
    private static let contentInset: CGFloat = 26
    private static let fill = MacTheme.card
    // The Mac row (`TaskRowView.macBody`): 8 above, 9 before the ring, 7 between ring and title, SF 13.
    private static let rowTop: CGFloat = 8
    private static let rowLeading: CGFloat = 9
    private static let headerGap: CGFloat = 7
    private static let headerAlignment = VerticalAlignment.rowTitleMid
    private static let titleFont = Font.system(size: 13)
    #else
    private static let padding: CGFloat = 14
    private static let contentInset: CGFloat = Theme.checkTarget
    private static let fill = Color(.cell)
    // The iOS row: the ring's 44pt target at the top-left of the row, the title 10 down beside it.
    private static let rowTop: CGFloat = 0
    private static let rowLeading: CGFloat = 0
    private static let headerGap: CGFloat = Theme.checkGap
    private static let headerAlignment = VerticalAlignment.top
    private static let titleFont = Theme.rowTitle
    #endif

    /// When (marigold), Deadline (coral once today or past) and labels, each a button that edits it.
    @ViewBuilder private var chips: some View {
        let now = Date()
        FlowChips {
            Button { editing = .when } label: {
                CriaChip(
                    text: task.startDate.map { DueDates.label($0, now: now, display: dateDisplay) } ?? "When",
                    systemImage: TaskSymbol.when, tint: Color(.warningText)
                )
                .touchExpanded(vertical: 9)
            }
            .accessibilityLabel(task.startDate == nil ? "Set when" : "When, \(DueDates.label(task.startDate ?? "", now: now))")
            Button { editing = .deadline } label: {
                CriaChip(
                    text: task.dueDate.map { DueDates.label($0, now: now, display: dateDisplay) } ?? "Deadline",
                    systemImage: task.repeatAfter > 0 ? "repeat" : "flag",
                    tint: task.dueDate.map { DueDates.isDeadlinePressing($0, now: now) } == true
                        ? Color(.destructive) : Color(.mutedForeground)
                )
                .touchExpanded(vertical: 9)
            }
            .accessibilityLabel(task.dueDate == nil ? "Set deadline" : "Deadline, \(DueDates.label(task.dueDate ?? "", now: now))")
            ForEach(item.labels.prefix(4), id: \.localId) { label in
                Button { cellEdit = .labels(task.localId) } label: {
                    CriaChip(text: label.title, systemImage: "tag", tint: Color(hexString: label.hexColor) ?? Color(.info))
                        .touchExpanded(vertical: 9)
                }
                .accessibilityHint("Edits the labels")
            }
        }
        .buttonStyle(.plain)
    }

    /// Star, priority, reminder, labels and people in place (repeat is in the Deadline sheet); everything else in All
    /// details.
    private var fieldBar: some View {
        HStack(spacing: 4) {
            fieldButton(task.isFavorite ? "Unstar" : "Star", systemImage: task.isFavorite ? "star.fill" : "star") {
                save(TaskPatch(isFavorite: !task.isFavorite))
            }
            Menu {
                ForEach(TableCells.priorityNames.indices, id: \.self) { level in
                    Button(TableCells.priorityNames[level]) { save(TaskPatch(priority: level)) }
                }
            } label: {
                // In the priority's colour once set.
                Image(systemName: TaskSymbol.priority)
                    .foregroundStyle(ThemeToken.priority(task.priority).map { Color($0) } ?? Color(.mutedForeground))
                    .frame(width: Self.iconTarget, height: Self.iconTarget)
                    .touchExpanded(horizontal: 2, vertical: 4)
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .accessibilityLabel("Priority")
            .accessibilityValue(TableCells.priorityName(task.priority) ?? "None")
            InlineReminderMenu(services: services, task: task, size: Self.iconTarget) { failure = $0 }
            fieldButton("Labels", systemImage: "tag") { cellEdit = .labels(task.localId) }
            fieldButton("Assignees", systemImage: "person.crop.circle.badge.plus") { cellEdit = .assignees(task.localId) }
            TaskTimerButton(services: services, task: task, size: Self.iconTarget)
            Spacer(minLength: 0)
            Button(action: onAllDetails) {
                Label("All details", systemImage: "ellipsis.circle").labelStyle(.titleAndIcon)
            }
            .buttonStyle(.plain)
            .font(Theme.chip)
            .keyboardShortcut("i", modifiers: .command)
        }
        .foregroundStyle(Color(.mutedForeground))
        .popover(item: $cellEdit) { edit in
            TableCellEditSheet(services: services, edit: edit) { failure = $0 }
        }
    }

    #if os(macOS)
    private static let iconTarget: CGFloat = 26
    #else
    private static let iconTarget: CGFloat = 36
    #endif

    private func fieldButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .frame(width: Self.iconTarget, height: Self.iconTarget)
                .touchExpanded(horizontal: 2, vertical: 4)
        }
        .buttonStyle(.plain)
        .macPointer()
        .accessibilityLabel(title)
    }

    @ViewBuilder private func dateSheet(_ field: DateField) -> some View {
        switch field {
        case .when:
            DateSheet(title: "When", iso: task.startDate) { iso, _ in
                var patch = TaskPatch()
                patch.startDate = iso
                save(patch)
            }
        case .deadline:
            DateSheet(
                title: "Deadline", iso: task.dueDate,
                repeatValue: RepeatValue(after: task.repeatAfter, mode: task.repeatMode)
            ) { iso, chosen in
                var patch = TaskPatch(dueDate: iso)
                if let chosen, chosen != RepeatValue(after: task.repeatAfter, mode: task.repeatMode) {
                    patch.repeatAfter = chosen.after
                    patch.repeatMode = chosen.mode
                }
                save(patch)
            }
        }
    }

    private func onClose() {
        withMotion(.snappy(duration: 0.25)) { inline?.id = nil }
    }

    /// The full task: the Mac's floating inspector, or the task screen pushed on iOS.
    private func onAllDetails() {
        if let openTask {
            openTask(task.localId)
        } else {
            navigation?.state.push(.task(task.localId))
        }
    }

    private func save(_ patch: TaskPatch) {
        do {
            try undo.updateTask(services, localId: task.localId, patch: patch)
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }
}

/// Chips that wrap onto a new line instead of truncating.
private struct FlowChips: Layout {
    var spacing: CGFloat = 6
    /// Between wrapped lines: wider on touch, where each chip's tap area reaches past the chip.
    #if os(iOS)
    var lineSpacing: CGFloat = 14
    #else
    var lineSpacing: CGFloat = 6
    #endif

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.last.map { $0.maxY } ?? 0
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(width: bounds.width, subviews: subviews)
        for row in rows {
            var cursor = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: cursor, y: bounds.minY + row.minY), proposal: ProposedViewSize(size))
                cursor += size.width + spacing
            }
        }
    }

    private struct Row {
        var indices: [Int] = []
        var minY: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
        var maxY: CGFloat { minY + height }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            var row = rows[rows.count - 1]
            if !row.indices.isEmpty, row.width + spacing + size.width > width {
                rows.append(Row(minY: row.maxY + lineSpacing))
                row = rows[rows.count - 1]
            }
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}
