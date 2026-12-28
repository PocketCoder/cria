import CoreSpotlight
import CriaKit
import Foundation
import WidgetKit

/// Things that follow data changes: past reminders are cleared, the Today widget reloads and Spotlight re-indexes open
/// tasks. Runs for the life of the signed-in shell.
enum SyncSideEffects {
    static func run(services: AppServices) async {
        try? services.store.clearPastReminders()
        await refresh(services.store)
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await afterSyncs(services) }
            group.addTask { await afterTaskChanges(services.store) }
        }
    }

    /// When a sync cycle ends.
    private static func afterSyncs(_ services: AppServices) async {
        var wasSyncing = false
        for await status in services.coordinator.status.subscribe() {
            if wasSyncing && !status.isSyncing {
                // A reminder that has gone off is done with; deleting it here also drops it from Vikunja.
                try? services.store.clearPastReminders()
                await refresh(services.store)
            }
            wasSyncing = status.isSyncing
        }
    }

    /// Local edits and announced pulls, a little after the last one so a burst reloads once.
    private static func afterTaskChanges(_ store: CriaStore) async {
        var pending: Task<Void, Never>?
        // The delayed refresh is a task of its own, so ending this one (sign-out) has to stop it too.
        defer { pending?.cancel() }
        for await kind in store.bus.subscribe() where kind == .tasks {
            pending?.cancel()
            pending = Task {
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { await refresh(store) }
            }
        }
    }

    static func refresh(_ store: CriaStore) async {
        WidgetCenter.shared.reloadAllTimelines()
        await SpotlightIndexer.shared.reindex(store: store)
    }
}

/// Open tasks in system search. Tapping a result arrives as a `cria://task/{localId}` link. An actor, because a sync
/// ending and a local edit can both ask for a re-index at the same moment.
actor SpotlightIndexer {
    static let shared = SpotlightIndexer()

    private static let domain = "io.cria.app.tasks"
    private static let limit = 500

    private struct Entry: Hashable, Sendable {
        let localId: String
        let title: String
        /// The due day as shown under the title. A full date, since "Today" would be wrong by tomorrow.
        let due: String?
    }

    /// What was last indexed. When nothing differs, skip the delete and re-add of up to 500 items.
    private var lastIndexed: [Entry]?
    /// The store to index next. A request made during a pass waits here, so passes never overlap.
    private var pending: CriaStore?
    private var isIndexing = false

    /// Removes every indexed task, e.g. on sign-out.
    func clear() async {
        lastIndexed = nil
        pending = nil
        try? await Self.replaceItems(with: [])
    }

    func reindex(store: CriaStore) async {
        pending = store
        guard !isIndexing else { return }
        isIndexing = true
        defer { isIndexing = false }
        while let next = pending {
            pending = nil
            await index(next)
        }
    }

    private func index(_ store: CriaStore) async {
        guard SignedInFlag.isSignedIn(), let tasks = try? store.tasks(matching: TaskQuery(includeDone: false)) else { return }
        let entries = tasks.prefix(Self.limit).map { task in
            Entry(localId: task.localId, title: task.title, due: task.dueDate.flatMap(Self.dayText))
        }
        guard entries != lastIndexed else { return }
        do {
            try await Self.replaceItems(with: entries)
            lastIndexed = entries
        } catch {
            // Not remembered, so the next sync or edit tries again.
            lastIndexed = nil
        }
        // Signed out while the items were being written: the previous account's titles must not stay in search.
        if !SignedInFlag.isSignedIn() { await clear() }
    }

    /// The due day in the device's time zone (an all-day date keeps its own day).
    private static func dayText(_ iso: String) -> String? {
        DueDates.calendarDate(iso)?.formatted(date: .abbreviated, time: .omitted)
    }

    private static func replaceItems(with entries: [Entry]) async throws {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        let items = entries.map { entry -> CSSearchableItem in
            let attributes = CSSearchableItemAttributeSet(contentType: .text)
            attributes.title = entry.title
            attributes.contentDescription = entry.due.map { "Due \($0)" }
            return CSSearchableItem(uniqueIdentifier: entry.localId, domainIdentifier: domain, attributeSet: attributes)
        }
        let index = CSSearchableIndex.default()
        try await index.deleteSearchableItems(withDomainIdentifiers: [domain])
        if !items.isEmpty { try await index.indexSearchableItems(items) }
    }
}
