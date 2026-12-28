import Foundation
import GRDB

/// Vikunja does not bump a task's `updated` for a comment, so the task pull can miss that a task became unread. The
/// notification poll (every 30 seconds) sees comments, mentions and assignments sooner: each new one marks its task
/// unread here. Each notification counts once, so a task read since stays read while the bell's item is unread.
public enum UnreadFromNotifications {
    /// The highest notification id already applied. Notification ids only grow.
    public static let defaultsKey = "cria.unreadNotificationMark"
    static let names: Set<String> = ["task.comment", "task.mentioned", "task.assigned"]

    /// The task server ids to mark unread, and the new mark. With no mark yet, nothing is applied: the server's own
    /// unread state, read by the pull, already covers older notifications.
    static func pending(_ items: [AppNotification], mark: Int?) -> (taskIds: [Int], mark: Int?) {
        let newest = items.map(\.id).max()
        guard let mark else { return ([], newest) }
        let ids = items.filter { $0.id > mark && !$0.isRead && names.contains($0.name) }.compactMap(\.parsed.taskServerId)
        return (Array(Set(ids)).sorted(), max(mark, newest ?? mark))
    }
}

extension CriaStore {
    /// Marks the tasks behind new comment, mention and assignment notifications unread on this device. Returns how
    /// many changed.
    @discardableResult
    public func applyUnread(from items: [AppNotification], defaults: UserDefaults = .standard) throws -> Int {
        let stored = defaults.object(forKey: UnreadFromNotifications.defaultsKey) as? Int
        let pending = UnreadFromNotifications.pending(items, mark: stored)
        if let mark = pending.mark, mark != stored { defaults.set(mark, forKey: UnreadFromNotifications.defaultsKey) }
        guard !pending.taskIds.isEmpty else { return 0 }
        let placeholders = Array(repeating: "?", count: pending.taskIds.count).joined(separator: ", ")
        let sql = "UPDATE tasks SET is_unread = 1 WHERE is_unread = 0 AND deleted = 0 AND server_id IN (\(placeholders))"
        let changed = try database.writer.read { connection in
            try Int.fetchOne(connection, sql: """
                SELECT COUNT(*) FROM tasks WHERE is_unread = 0 AND deleted = 0 AND server_id IN (\(placeholders))
                """, arguments: StatementArguments(pending.taskIds)) ?? 0
        }
        guard changed > 0 else { return 0 }
        try userWrite(announcing: [.tasks]) { connection in
            try connection.execute(sql: sql, arguments: StatementArguments(pending.taskIds))
        }
        return changed
    }
}
