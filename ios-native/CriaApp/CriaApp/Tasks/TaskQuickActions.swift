import CriaKit
import SwiftUI

/// The task a quick menu acts on: what its items need to know, from a board card or a Gantt row.
struct TaskQuickTarget: Equatable {
    let localId: String
    let title: String
    let done: Bool
    let priority: Int
    let dueDate: String?
    /// Nil leaves Favourites out, where the caller does not know it.
    var isFavorite: Bool?

    init(_ task: TaskRecord) {
        localId = task.localId
        title = task.title
        done = task.done
        priority = task.priority
        dueDate = task.dueDate
        isFavorite = task.isFavorite
    }

    init(_ node: GanttNode) {
        localId = node.taskLocalId
        title = node.title
        done = node.done
        priority = node.priority
        dueDate = node.dueDate
    }
}

/// What a quick menu item asks for next: a prompt on top of the board or chart, or a failure to show.
enum TaskQuickRequest: Equatable {
    case subtask, date
    case failed(String)
}

/// The actions behind press and hold on a board card or a Gantt bar (a right-click on the Mac). Used as menu content
/// and as the rows of `TaskQuickSheet`.
struct TaskQuickActions: View {
    let services: AppServices
    let target: TaskQuickTarget
    /// The board's other columns; empty leaves Move to out.
    var columns: [KanbanColumn] = []
    var onMove: (KanbanColumn) -> Void = { _ in }
    var onOpen: (() -> Void)?
    /// Nil leaves Delete out (a read-only board).
    var onDelete: (() -> Void)?
    /// Drawn as list rows rather than in a menu, where dividers would be rows of their own.
    var asRows = false
    /// Called after an item has acted, so a sheet of these can close.
    var onFinish: () -> Void = {}
    let onRequest: (TaskQuickRequest) -> Void
    @Environment(UndoCenter.self) private var undo: UndoCenter?

    var body: some View {
        if let onOpen {
            Button("Open", systemImage: "arrow.up.forward.square") { finish(onOpen) }
        }
        // The row menu's order and words (`TaskRowLink`), in the Mac menu's capitals there.
        Button(completeTitle, systemImage: "checkmark.circle") { write(TaskPatch(done: !target.done)) }
        if let isFavorite = target.isFavorite {
            Button(isFavorite ? "Remove from Favourites" : "Add to Favourites", systemImage: "star") {
                write(TaskPatch(isFavorite: !isFavorite))
            }
        }
        Button(Self.addSubtaskTitle, systemImage: "plus.square.on.square") { onRequest(.subtask) }
        DueDateMenu(dueDate: target.dueDate, onSet: { write(TaskPatch(dueDate: $0)) }, onPickDate: { onRequest(.date) })
        Menu("Priority", systemImage: "exclamationmark.circle") {
            ForEach(TableCells.priorityNames.indices.reversed(), id: \.self) { level in
                Button {
                    write(TaskPatch(priority: level))
                } label: {
                    if target.priority == level {
                        Label(TableCells.priorityNames[level], systemImage: "checkmark")
                    } else {
                        Text(TableCells.priorityNames[level])
                    }
                }
            }
        }
        if !columns.isEmpty {
            Menu("Move to", systemImage: "arrow.right") {
                ForEach(columns, id: \.bucket.localId) { column in
                    Button(column.bucket.title) { finish { onMove(column) } }
                }
            }
        }
        if !asRows { Divider() }
        Button("Duplicate", systemImage: "doc.on.doc") {
            attempt { _ = try services.store.duplicateTask(localId: target.localId) }
        }
        Button(Self.copyLinkTitle, systemImage: "link") { copyLink() }
        if let onDelete {
            if !asRows { Divider() }
            Button("Delete", systemImage: "trash", role: .destructive) { finish(onDelete) }
                .tint(Color(.destructive))
        }
    }

    #if os(macOS)
    private var completeTitle: String { target.done ? "Mark as Not Done" : "Mark as Done" }
    private static let addSubtaskTitle = "Add Subtask\u{2026}"
    private static let copyLinkTitle = "Copy Link"
    #else
    private var completeTitle: String { target.done ? "Mark as not done" : "Complete" }
    private static let addSubtaskTitle = "Add subtask"
    private static let copyLinkTitle = "Copy link"
    #endif

    private func finish(_ work: () -> Void) {
        work()
        onFinish()
    }

    private func write(_ patch: TaskPatch) {
        attempt { try undo.updateTask(services, localId: target.localId, patch: patch) }
    }

    private func attempt(_ work: () throws -> Void) {
        do {
            try work()
            onFinish()
        } catch {
            onRequest(.failed(ErrorMessage.text(for: error)))
        }
    }

    private func copyLink() {
        guard let task = try? services.store.task(localId: target.localId), let url = services.taskWebURL(task) else {
            onRequest(.failed("This task has no link yet. It gets one once it has synced."))
            return
        }
        Pasteboard.copy(url.absoluteString)
        Haptics.success()
        onFinish()
    }
}

/// The due date submenu of the row, card and bar menus: the presets, a date sheet and clearing it.
struct DueDateMenu: View {
    let dueDate: String?
    /// An empty value clears the date, as the task's own date rows do.
    let onSet: (String) -> Void
    let onPickDate: () -> Void

    #if os(macOS)
    private static let title = "Due Date"
    #else
    private static let title = "Due date"
    #endif

    var body: some View {
        Menu(Self.title, systemImage: TaskSymbol.due) {
            ForEach(QuickAddDatePreset.allCases, id: \.self) { preset in
                Button(preset.title) { onSet(preset.isoWithDefaultTime) }
            }
            Divider()
            Button("Pick a date\u{2026}", action: onPickDate)
            Button("No date") { onSet("") }.disabled((dueDate ?? "").isEmpty)
        }
    }
}

/// The prompts a quick menu opens: a subtask's name, the due date sheet, and an alert when something did not save.
struct TaskQuickPrompts: ViewModifier {
    let services: AppServices
    /// Nil until something is asked for, on a board, whose cards share one set of prompts.
    let target: TaskQuickTarget?
    @Binding var request: TaskQuickRequest?
    /// Told about a new subtask, so a board can put it in its parent's column.
    var onSubtask: (TaskRecord) -> Void = { _ in }
    @Environment(UndoCenter.self) private var undo: UndoCenter?

    func body(content: Content) -> some View {
        content
            #if os(iOS)
            .sheet(isPresented: showing(.subtask)) {
                if let target {
                    SubtaskSheet(
                        services: services, parentLocalId: target.localId, parentTitle: target.title, onSubtask: onSubtask,
                        onFailure: { request = .failed($0) }
                    )
                }
            }
            #else
            .sheet(isPresented: showing(.subtask)) {
                MacSubtaskPrompt(parentTitle: target?.title ?? "", onAdd: addSubtask)
            }
            #endif
            .sheet(isPresented: showing(.date)) {
                if let target {
                    DateSheet(title: "Due date", iso: target.dueDate) { iso, _ in
                        attempt { try undo.updateTask(services, localId: target.localId, patch: TaskPatch(dueDate: iso)) }
                    }
                }
            }
            .failureAlert(message: Binding(get: { failure }, set: { if $0 == nil { clear { $0.isFailure } } }))
    }

    private var failure: String? {
        if case .failed(let text)? = request { return text }
        return nil
    }

    private func showing(_ wanted: TaskQuickRequest) -> Binding<Bool> {
        Binding(get: { request == wanted }, set: { if !$0 { clear { $0 == wanted } } })
    }

    /// Closing one prompt must not drop a request made while it closed (a failure to show).
    private func clear(if matches: (TaskQuickRequest) -> Bool) {
        if let request, matches(request) { self.request = nil }
    }

    #if os(macOS)
    /// Read as quick add reads it: "Icing tomorrow !2" gets its date and priority.
    private func addSubtask(_ line: String) {
        guard let target else { return }
        attempt {
            onSubtask(try services.store.createSubtask(parentLocalId: target.localId, parsed: parseQuickAddLine(line)))
        }
    }
    #endif

    private func attempt(_ work: () throws -> Void) {
        do {
            try work()
        } catch {
            request = .failed(ErrorMessage.text(for: error))
        }
    }
}

extension TaskQuickRequest {
    fileprivate var isFailure: Bool {
        if case .failed = self { return true }
        return false
    }
}

#if os(iOS)
/// The quick actions as a sheet, for a Gantt bar: press and hold there starts a drag, so holding still opens this
/// in place of the system's menu, which would take the drag's touch.
struct TaskQuickSheet: View {
    let services: AppServices
    let target: TaskQuickTarget
    let onOpen: () -> Void
    let onDelete: () -> Void
    /// Runs once the sheet has gone, so the next prompt has somewhere to appear.
    let onRequest: (TaskQuickRequest) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                TaskQuickActions(
                    services: services, target: target, onOpen: onOpen, onDelete: onDelete, asRows: true,
                    onFinish: { dismiss() },
                    onRequest: { request in
                        onRequest(request)
                        dismiss()
                    }
                )
            }
            .criaSurface()
            .contentMargins(.top, 8, for: .scrollContent)
            .navigationTitle(target.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
#endif

#if os(macOS)
/// Asks for a subtask's name. A sheet, not an alert: an alert's text field cannot be given the keyboard, so typing
/// needed a click first.
private struct MacSubtaskPrompt: View {
    let parentTitle: String
    let onAdd: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @FocusState private var focused: Bool

    private var line: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Add subtask").font(Theme.headline)
            Text("Under \u{2018}\(parentTitle)\u{2019}")
                .font(Theme.caption)
                .foregroundStyle(Color(.mutedForeground))
                .lineLimit(2)
            TextField("Subtask", text: $title)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Add") {
                    onAdd(line)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(line.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 340)
        // A sheet opened from a list row would inherit the row's button style.
        .buttonStyle(.automatic)
        .onAppear { focused = true }
    }
}
#endif
