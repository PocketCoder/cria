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
    /// When the server last answered whether it tracks time; a failed check is not remembered.
    private var checkedAvailability: Date?
    /// Changes at sign-out, so a request still in flight cannot write the old account's timer into the next one.
    private var account = 0

    /// Forgets the account: call at sign-out.
    func reset() {
        account += 1
        revision += 1
        isAvailable = false
        running = nil
        runningTaskLocalId = nil
        failure = nil
        userId = nil
        checkedAvailability = nil
        TimerLiveActivity.sync(nil, title: "", taskLocalId: nil)
    }

    /// Refreshes once a minute until cancelled (the caller's view goes or the app leaves the foreground).
    func run(_ services: AppServices) async {
        while !Task.isCancelled {
            await refresh(services)
            try? await Task.sleep(for: .seconds(60))
        }
    }

    func refresh(_ services: AppServices) async {
        let account = account
        if LinkShareSessionFlag.isActive() {
            isAvailable = false
            setRunning(nil, services: services)
            return
        }
        // `/info` again every ten minutes at most: a licence rarely changes.
        if checkedAvailability.map({ Date().timeIntervalSince($0) > 600 }) ?? true {
            // On a failure keep the last answer; the next minute asks again.
            if let supported = try? await services.api.checkTimeTracking() {
                guard account == self.account else { return }
                isAvailable = supported
                checkedAvailability = Date()
            }
        }
        guard account == self.account else { return }
        guard isAvailable else {
            setRunning(nil, services: services)
            return
        }
        if userId == nil {
            // Without the id, someone else's running timer could pass for this user's.
            guard let found = try? await services.api.currentUser().id, account == self.account else { return }
            userId = found
        }
        let before = revision
        // A failed read keeps what is shown: the next minute tries again.
        let current: TimeEntry?
        do {
            current = try await services.api.runningTimer(userId: userId)
        } catch {
            return
        }
        // A start or stop while this was being read (or a sign-out) is newer than the answer: Stop must not come undone.
        guard before == revision else { return }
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
        let account = account
        do {
            let entry = try await services.api.startTimer(taskServerId: serverId)
            guard account == self.account else { return }
            running = entry
            runningTaskLocalId = task.localId
            revision += 1
            TimerLiveActivity.sync(entry, title: task.title, taskLocalId: task.localId)
            Haptics.success()
        } catch {
            if account == self.account { failure = ErrorMessage.text(for: error) }
        }
    }

    func stop(_ services: AppServices) async {
        let account = account
        do {
            try await services.api.stopTimer()
            guard account == self.account else { return }
            running = nil
            runningTaskLocalId = nil
            revision += 1
            TimerLiveActivity.sync(nil, title: "", taskLocalId: nil)
        } catch {
            if account == self.account { failure = ErrorMessage.text(for: error) }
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
