import CriaKit
import SwiftUI

/// The inline card's timer: a play button, or the running clock with stop when this task's timer runs.
struct TaskTimerButton: View {
    let services: AppServices
    let task: TaskRecord
    var size: CGFloat = 36
    private var tracker: TimeTracker { TimeTracker.shared }

    var body: some View {
        if tracker.isAvailable {
            if tracker.isRunning(taskLocalId: task.localId), let entry = tracker.running {
                Button { Task { await tracker.stop(services) } } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "stop.fill").font(.system(size: 12))
                        RunningClock(entry: entry).font(Theme.chip.monospacedDigit())
                    }
                    .padding(.horizontal, 8)
                    .frame(height: size)
                    .foregroundStyle(Color(.primary))
                    .touchExpanded(vertical: 4)
                }
                .buttonStyle(.plain)
                .macPointer()
                .accessibilityLabel("Stop timer")
            } else {
                Button { Task { await tracker.start(task, services: services) } } label: {
                    Image(systemName: "timer")
                        .frame(width: size, height: size)
                        .touchExpanded(horizontal: 2, vertical: 4)
                }
                .buttonStyle(.plain)
                .macPointer()
                .disabled(task.serverId == nil)
                .accessibilityLabel("Start timer")
            }
        }
    }
}

/// A running timer's elapsed time, ticking each second.
struct RunningClock: View {
    let entry: TimeEntry

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(TimeTotals.clock(entry.duration(now: context.date)))
        }
    }
}

/// "Today 1h 20m · Total 3h 05m" on the inline card, once the task has tracked time.
struct TaskTimeTotals: View {
    let services: AppServices
    let task: TaskRecord
    @State private var model = TaskTimeEntries()
    private var tracker: TimeTracker { TimeTracker.shared }

    var body: some View {
        Group {
            if tracker.isAvailable, !model.entries.isEmpty {
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    let today = TimeTotals.short(TimeTotals.today(model.entries, now: context.date))
                    let total = TimeTotals.short(TimeTotals.total(model.entries, now: context.date))
                    Label("Today \(today) · Total \(total)", systemImage: "timer")
                        .font(Theme.chip)
                        .foregroundStyle(Color(.mutedForeground))
                }
            }
        }
        .task(id: "\(task.localId)-\(tracker.revision)-\(tracker.isAvailable)") { await model.load(task, services: services) }
    }
}

/// The task's time entries in All details: totals, start or stop, and each entry with its day and length.
struct TimeEntriesSection: View {
    let services: AppServices
    let task: TaskRecord
    @State private var model = TaskTimeEntries()
    @State private var failure: String?
    @State private var editing: EntryEdit?
    /// The entry waiting for a yes: the server deletes it at once, so there is no undo.
    @State private var deleting: TimeEntry?
    private var tracker: TimeTracker { TimeTracker.shared }

    /// The sheet's subject: an entry to edit, or nil to add one.
    private struct EntryEdit: Identifiable {
        let entry: TimeEntry?
        var id: Int { entry?.id ?? -1 }
    }

    var body: some View {
        if tracker.isAvailable {
            Section("Time") {
                HStack {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        Text("Total \(TimeTotals.short(TimeTotals.total(model.entries, now: context.date)))")
                            .font(Theme.rowTitle)
                    }
                    Spacer()
                    TaskTimerButton(services: services, task: task, size: max(28, Theme.touchTarget))
                }
                Button("Add Time", systemImage: "plus") { editing = EntryEdit(entry: nil) }
                    .disabled(task.serverId == nil)
                ForEach(model.entries) { entry in
                    Button { editing = EntryEdit(entry: entry) } label: { row(entry).contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Edits this entry")
                        .contextMenu {
                            Button("Edit Entry", systemImage: "pencil") { editing = EntryEdit(entry: entry) }
                            Button("Delete Entry", systemImage: "trash", role: .destructive) { deleting = entry }
                                .disabled(entry.isRunning)
                        }
                        .swipeActions(edge: .trailing) {
                            if !entry.isRunning {
                                Button("Delete", systemImage: "trash") { deleting = entry }.tint(Color(.destructive))
                            }
                        }
                }
            }
            .task(id: "\(task.localId)-\(tracker.revision)") { await model.load(task, services: services) }
            .sheet(item: $editing) { edit in
                if let serverId = task.serverId {
                    TimeEntryEditor(services: services, taskServerId: serverId, entry: edit.entry) {
                        Task { await tracker.entriesChanged(services) }
                    }
                }
            }
            .alert(
                "Delete this time entry?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                presenting: deleting
            ) { entry in
                Button("Delete", role: .destructive) { delete(entry) }
                Button("Cancel", role: .cancel) {}
            } message: { entry in
                Text("\(TimeTotals.short(entry.duration())) will be removed. This cannot be undone.")
            }
            .failureAlert("Could not delete", message: $failure)
        }
    }

    private func row(_ entry: TimeEntry) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.start?.formatted(date: .abbreviated, time: .shortened) ?? "")
                    .font(Theme.rowTitle)
                if let user = entry.user?.name ?? entry.user?.username, !user.isEmpty {
                    Text(user).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                }
                if let comment = entry.comment, !comment.isEmpty {
                    Text(comment).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                }
            }
            Spacer()
            if entry.isRunning {
                RunningClock(entry: entry).font(Theme.rowTitle.monospacedDigit()).foregroundStyle(Color(.primary))
            } else {
                Text(TimeTotals.short(entry.duration())).font(Theme.rowTitle.monospacedDigit())
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func delete(_ entry: TimeEntry) {
        Task {
            do {
                try await model.delete(entry, services: services)
            } catch {
                failure = ErrorMessage.text(for: error)
            }
        }
    }
}

/// The running timer, always in view above the iOS tab bar. Tap the title to open its task.
struct RunningTimerBar: View {
    let services: AppServices
    /// Off in the tab bar's accessory (iOS 26.1), where the system draws the glass around it.
    var drawsCard = true
    var onOpen: (String) -> Void
    private var tracker: TimeTracker { TimeTracker.shared }

    var body: some View {
        if let entry = tracker.running {
            HStack(spacing: 10) {
                Circle().fill(Color(.primary)).frame(width: 8, height: 8)
                Button {
                    if let id = tracker.runningTaskLocalId { onOpen(id) }
                } label: {
                    Text(tracker.runningTitle(services)).font(Theme.rowTitle).lineLimit(1)
                }
                .buttonStyle(.plain)
                .disabled(tracker.runningTaskLocalId == nil)
                Spacer(minLength: 4)
                RunningClock(entry: entry).font(Theme.rowTitle.monospacedDigit()).foregroundStyle(Color(.primary))
                Button { Task { await tracker.stop(services) } } label: {
                    Image(systemName: "stop.fill").font(.system(size: 13))
                        .frame(width: 32, height: 32)
                        .background(Color(.primary).opacity(0.12), in: Circle())
                        .touchExpanded(horizontal: 6, vertical: 6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Stop timer")
            }
            .padding(.leading, 14)
            .padding(.trailing, 6)
            .padding(.vertical, drawsCard ? 6 : 0)
            .modifier(TimerCard(isEnabled: drawsCard))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Timer running")
        }
    }
}

/// The card around the running timer where the tab bar has no accessory to hold it.
private struct TimerCard: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
            content
                .background(Color(.cell), in: shape)
                .overlay { shape.strokeBorder(Color(.border), lineWidth: 1) }
                .shadow(color: Color.black.opacity(0.08), radius: 10, y: 4)
        } else {
            content
        }
    }
}

/// A failed start or stop, said once by the shell.
struct TimerFailureAlert: ViewModifier {
    private var tracker: TimeTracker { TimeTracker.shared }

    func body(content: Content) -> some View {
        content.alert(
            "Timer", isPresented: Binding(get: { tracker.failure != nil }, set: { if !$0 { tracker.failure = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(tracker.failure ?? "")
        }
    }
}
