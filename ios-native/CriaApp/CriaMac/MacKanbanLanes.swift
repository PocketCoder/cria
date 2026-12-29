import CriaKit
import SwiftUI

/// The board grouped by parent: one row per family, its parent as the row's header and its subtasks in the columns
/// they sit in, then a "No parent" row for everything else. Cards drag between columns inside a row; dropping one on
/// another row's cell moves it to that column too (its parent does not change).
struct MacKanbanLanes: View {
    private static let headerWidth: CGFloat = 200
    private static let columnWidth: CGFloat = 272
    private static let spacing: CGFloat = 12

    let services: AppServices
    /// Shared by every card on the board.
    let prompts: KanbanPrompts
    let columns: [KanbanColumn]
    let lanes: [KanbanLane]
    let labels: [String: [LabelRecord]]
    let subtaskInfo: KanbanSubtaskInfo
    /// Assignees by task local id, for the cards' avatars.
    let assignees: [String: [AssigneeRecord]]
    let readOnly: Bool
    /// Moves a task to the end of a column.
    let onMove: (String, KanbanColumn) -> Void
    @Environment(\.taskOpener) private var openTask
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @State private var failure: String?

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Self.spacing) {
                    Color.clear.frame(width: Self.headerWidth, height: 1)
                    ForEach(columns, id: \.bucket.localId) { column in
                        HStack(spacing: 6) {
                            Text(column.bucket.title).font(KanbanColumnView.titleFont)
                            Text("\(column.tasks.count)").font(.system(size: 12)).foregroundStyle(KanbanColumnView.countColour)
                        }
                        .frame(width: Self.columnWidth, height: KanbanColumnView.headerHeight, alignment: .leading)
                        .padding(.leading, 8)
                    }
                }
                ForEach(lanes) { lane in row(lane) }
            }
            .padding(16)
        }
        .scrollIndicators(Theme.horizontalScrollIndicators)
        .failureAlert(message: $failure)
    }

    /// False when the change was refused (the alert says why).
    private func toggleDone(_ task: TaskRecord) -> Bool {
        do {
            try undo.updateTask(services, localId: task.localId, patch: TaskPatch(done: !task.done))
            return true
        } catch {
            failure = ErrorMessage.text(for: error)
            return false
        }
    }

    private func row(_ lane: KanbanLane) -> some View {
        HStack(alignment: .top, spacing: Self.spacing) {
            header(lane).frame(width: Self.headerWidth, alignment: .leading)
            ForEach(columns, id: \.bucket.localId) { column in
                cell(lane.cell(column.bucket.localId), in: column)
            }
        }
        .padding(.vertical, 10)
        .overlay(alignment: .top) { Rectangle().fill(Color(.border)).frame(height: 0.5) }
    }

    @ViewBuilder private func header(_ lane: KanbanLane) -> some View {
        if let parent = lane.parent {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: Theme.checkGap) {
                    PriorityCheck(priority: parent.priority, isDone: parent.done, size: 16) {
                        toggleDone(parent)
                    }
                    Button { openTask?(parent.localId) } label: {
                        Text(parent.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(parent.done ? Color(.mutedForeground) : Color(.foreground))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .macPointer()
                    if let progress = subtaskInfo.progress[parent.localId] {
                        MacSignal.subtasks(done: progress.done, total: progress.total).font(.system(size: 12))
                    }
                }
                if let home = columns.first(where: { $0.bucket.localId == lane.parentColumn }) {
                    Text("In \(home.bucket.title)")
                        .font(.system(size: 12))
                        .foregroundStyle(MacTheme.label2)
                        .padding(.leading, 16 + Theme.checkGap)
                }
            }
            .padding(.top, 8)
        } else {
            Text("No parent")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(MacTheme.label2)
                .padding(.top, 8)
        }
    }

    private func cell(_ tasks: [TaskRecord], in column: KanbanColumn) -> some View {
        VStack(spacing: 6) {
            ForEach(tasks, id: \.localId) { task in card(task, in: column) }
        }
        .padding(8)
        .frame(width: Self.columnWidth, alignment: .top)
        .frame(minHeight: 44, alignment: .top)
        .background(MacTheme.fill, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .modifier(KanbanDropTarget(enabled: !readOnly) { taskId in
            guard !column.tasks.contains(where: { $0.localId == taskId }) else { return false }
            onMove(taskId, column)
            return true
        })
    }

    private func card(_ task: TaskRecord, in column: KanbanColumn) -> some View {
        KanbanCardView(
            services: services, task: task, prompts: prompts, labels: labels[task.localId] ?? [],
            assignees: assignees[task.localId] ?? [],
            moveTargets: readOnly ? [] : columns.filter { $0.bucket.localId != column.bucket.localId },
            onMove: { onMove(task.localId, $0) },
            onDragStart: readOnly ? nil : {},
            progress: subtaskInfo.progress[task.localId]
        )
    }
}
