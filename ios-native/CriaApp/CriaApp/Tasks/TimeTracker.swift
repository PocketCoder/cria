import CriaKit
import Observation
import SwiftUI

/// The running timer and whether the server tracks time (design: time tracking option A, a timer on the task, always
/// in view). Vikunja's time tracking is a pro feature on API v2, so on other servers everything here stays hidden.
/// The timer lives on the server: refreshed every minute while the app is open, so a timer started elsewhere shows.
@MainActor @Observable
final class TimeTracker {
    static let shared = TimeTracker()

    private(set) var isAvailable = false
    private(set) var running: TimeEntry?
    /// The running timer's task on this device, to open it from the bar.
    private(set) var runningTaskLocalId: String?
    /// Bumped by a start or stop here, so open totals reload.
    private(set) var revision = 0
    var failure: String?
    private var userId: Int?
    private var checkedAvailability: Date?

    /// Refreshes once a minute until cancelled (the caller's view goes or the app leaves the foreground).
    func run(_ services: AppServices) async {
        while !Task.isCancelled {
            await refresh(services)
            try? await Task.sleep(for: .seconds(60))
        }
    }

    func refresh(_ services: AppServices) async {
        if LinkShareSessionFlag.isActive() {
            isAvailable = false
            setRunning(nil, services: services)
            return
        }
        // `/info` again every ten minutes at most: a licence rarely changes.
        if checkedAvailability.map({ Date().timeIntervalSince($0) > 600 }) ?? true {
            isAvailable = await services.api.supportsTimeTracking()
            checkedAvailability = Date()
        }
        guard isAvailable else {
            setRunning(nil, services: services)
            return
        }
        if userId == nil { userId = try? await services.api.currentUser().id }
        // A failed read keeps what is shown: the next minute tries again.
        let current: TimeEntry?
        do {
            current = try await services.api.runningTimer(userId: userId)
        } catch {
            return
        }
        setRunning(current, services: services)
    }

    /// An entry was added or edited here: totals reload, and the running timer is read again in case its start moved.
    func entriesChanged(_ services: AppServices) async {
        revision += 1
        await refresh(services)
    }

    func isRunning(taskLocalId: String) -> Bool {
        running != nil && runningTaskLocalId == taskLocalId
    }

    func start(_ task: TaskRecord, services: AppServices) async {
        guard let serverId = task.serverId else {
            failure = "This task has not reached the server yet. Try again once it has synced."
            return
        }
        do {
            let entry = try await services.api.startTimer(taskServerId: serverId)
            running = entry
            runningTaskLocalId = task.localId
            revision += 1
            TimerLiveActivity.sync(entry, title: task.title, taskLocalId: task.localId)
            Haptics.success()
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }

    func stop(_ services: AppServices) async {
        do {
            try await services.api.stopTimer()
            running = nil
            runningTaskLocalId = nil
            revision += 1
            TimerLiveActivity.sync(nil, title: "", taskLocalId: nil)
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }

    /// The running timer's task title: the server's, else the stored task's.
    func runningTitle(_ services: AppServices) -> String {
        if let title = running?.taskTitle, !title.isEmpty { return title }
        if let localId = runningTaskLocalId, let task = try? services.store.task(localId: localId) { return task.title }
        return "Timer"
    }

    private func setRunning(_ entry: TimeEntry?, services: AppServices) {
        guard entry != running else { return }
        running = entry
        runningTaskLocalId = entry?.taskId.flatMap { try? services.store.taskLocalId(serverId: $0) }
        revision += 1
        TimerLiveActivity.sync(entry, title: runningTitle(services), taskLocalId: runningTaskLocalId)
    }
}

/// One task's entries, read from the server when a card or the details open and after each start or stop.
@MainActor @Observable
final class TaskTimeEntries {
    private(set) var entries: [TimeEntry] = []
    private(set) var loaded = false

    func load(_ task: TaskRecord, services: AppServices) async {
        guard TimeTracker.shared.isAvailable, let serverId = task.serverId else { return }
        if let fresh = try? await services.api.timeEntries(taskServerId: serverId) {
            entries = fresh.sorted { $0.startTime > $1.startTime }
            loaded = true
        }
    }

    func delete(_ entry: TimeEntry, services: AppServices) async throws {
        try await services.api.deleteTimeEntry(id: entry.id)
        entries.removeAll { $0.id == entry.id }
    }
}
