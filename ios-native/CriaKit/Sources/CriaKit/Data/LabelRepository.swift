import Foundation
import GRDB

public struct LabelRecord: Equatable, Sendable {
    public let localId: String
    public let serverId: Int?
    public let title: String
    public let description: String?
    public let hexColor: String?
    public let updatedAt: String

    init(row: Row) {
        localId = row["local_id"]
        serverId = row["server_id"]
        title = row["title"]
        description = row["description"]
        hexColor = row["hex_color"]
        updatedAt = row["updated_at"]
    }
}

extension CriaStore {
    static let labelColumns = "local_id, server_id, title, description, hex_color, updated_at"

    /// Open tasks per label (local id), for the Browse list.
    public func openTaskCountsByLabel() throws -> [String: Int] {
        try database.writer.read { connection in
            var counts: [String: Int] = [:]
            for row in try Row.fetchAll(connection, sql: """
                SELECT tl.label_local_id AS label, COUNT(*) AS n
                  FROM task_labels tl JOIN tasks t ON t.local_id = tl.task_local_id
                 WHERE tl.deleted = 0 AND t.deleted = 0 AND t.done = 0
                 GROUP BY tl.label_local_id
                """) {
                counts[row["label"]] = row["n"]
            }
            return counts
        }
    }

    public func labels() throws -> [LabelRecord] {
        try database.writer.read(CriaStore.fetchLabels)
    }

    static func fetchLabels(_ connection: Database) throws -> [LabelRecord] {
        try Row.fetchAll(connection, sql: """
            SELECT \(CriaStore.labelColumns) FROM labels
             WHERE deleted = 0 ORDER BY title COLLATE NOCASE ASC
            """).map(LabelRecord.init(row:))
    }

    public func labels(forTask taskLocalId: String) throws -> [LabelRecord] {
        try database.writer.read { connection in try CriaStore.fetchLabels(connection, forTask: taskLocalId) }
    }

    static func fetchLabels(_ connection: Database, forTask taskLocalId: String) throws -> [LabelRecord] {
        try Row.fetchAll(connection, sql: """
            SELECT l.local_id, l.server_id, l.title, l.description, l.hex_color, l.updated_at
              FROM labels l
              JOIN task_labels tl ON tl.label_local_id = l.local_id
             WHERE tl.task_local_id = ? AND tl.deleted = 0 AND l.deleted = 0
             ORDER BY l.title COLLATE NOCASE ASC
            """, arguments: [taskLocalId]).map(LabelRecord.init(row:))
    }

    /// Silent server merge for one label. A dirty row is left alone; if the server also changed it, a conflict is recorded.
    @discardableResult
    public func upsertLabelFromServer(_ payload: LabelResponse, rawJSON: String, in held: Database? = nil) throws -> String {
        try inWrite(held) { connection -> String in
            let now = isoNow()
            let existing = try Row.fetchOne(
                connection, sql: "SELECT local_id, dirty, deleted, last_synced FROM labels WHERE server_id = ?", arguments: [payload.id]
            )
            if let existing {
                let localId: String = existing["local_id"]
                let dirty: Bool = existing["dirty"]
                let deleted: Bool = existing["deleted"]
                if dirty && !deleted {
                    try CriaStore.recordSyncedEntityConflict(
                        connection, entityType: "label", localId: localId, lastSynced: existing["last_synced"],
                        remoteJSON: rawJSON, now: now
                    )
                }
                if !dirty && !deleted {
                    try connection.execute(sql: """
                        UPDATE labels SET title = ?, description = ?, hex_color = ?, updated_at = ?,
                               synced_at = ?, last_synced = ?, dirty = 0, deleted = 0
                         WHERE local_id = ?
                        """, arguments: [
                            payload.title, payload.description, payload.hexColor, payload.updated ?? now,
                            now, rawJSON, localId
                        ])
                }
                return localId
            }
            let localId = UUID().uuidString
            try connection.execute(sql: """
                INSERT INTO labels (local_id, server_id, title, description, hex_color, updated_at,
                       synced_at, last_synced, dirty, deleted)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, 0)
                """, arguments: [
                    localId, payload.id, payload.title, payload.description, payload.hexColor,
                    payload.updated ?? now, now, rawJSON
                ])
            return localId
        }
    }

    /// User mutation: links the label to the task, or unlinks it if already linked. Queues the change.
    public func toggleTaskLabel(taskLocalId: String, labelLocalId: String) throws {
        try userWrite(announcing: [.tasks, .labels, .outbox]) { connection in
            try CriaStore.toggleTaskLabel(connection, taskLocalId: taskLocalId, labelLocalId: labelLocalId)
        }
    }

    static func toggleTaskLabel(_ connection: Database, taskLocalId: String, labelLocalId: String) throws {
        let now = isoNow()
        let linked = try Bool.fetchOne(connection, sql: """
            SELECT EXISTS(SELECT 1 FROM task_labels
                           WHERE task_local_id = ? AND label_local_id = ? AND deleted = 0)
            """, arguments: [taskLocalId, labelLocalId]) ?? false
        let nowDeleted = linked
        try connection.execute(sql: """
            INSERT INTO task_labels (task_local_id, label_local_id, updated_at, dirty, deleted)
            VALUES (?, ?, ?, 1, ?)
            ON CONFLICT (task_local_id, label_local_id)
            DO UPDATE SET deleted = excluded.deleted, dirty = 1, updated_at = excluded.updated_at
            """, arguments: [taskLocalId, labelLocalId, now, nowDeleted])
        let entityId = "\(taskLocalId):\(labelLocalId)"
        try connection.enqueue(
            .taskLabel,
            localId: entityId,
            operation: nowDeleted ? .delete : .create,
            payload: ["task_local_id": taskLocalId, "label_local_id": labelLocalId],
            at: now
        )
    }

    /// Silent: replaces a task's reminders with the server's. Skipped while the task has a pending local edit (a
    /// reminder added offline would be wiped, and the queued update would then send the server's list). Reminders that
    /// already fired stay marked as fired, so a pull cannot make them notify again.
    public func replaceRemindersFromServer(
        taskLocalId: String, _ reminders: [TaskReminderResponse], in held: Database? = nil
    ) throws {
        try inWrite(held) { connection in
            let dirty = try Bool.fetchOne(connection, sql: "SELECT dirty FROM tasks WHERE local_id = ?", arguments: [taskLocalId])
            guard dirty != true else { return }
            let fired = try Row.fetchAll(connection, sql: """
                SELECT reminder_at, relative_period, relative_to FROM task_reminders WHERE task_local_id = ? AND notified = 1
                """, arguments: [taskLocalId]).map {
                ReminderKey(reminderAt: $0["reminder_at"], relativePeriod: $0["relative_period"], relativeTo: $0["relative_to"])
            }
            try connection.execute(sql: "DELETE FROM task_reminders WHERE task_local_id = ?", arguments: [taskLocalId])
            for reminder in reminders {
                let triggerAt = normaliseDate(reminder.reminder)
                // Vikunja sends `relative_to: ""` and `relative_period: 0` for a fixed-time reminder; store that as
                // absolute (no anchor), or it reads back as "at" with nothing after it.
                let anchor = reminder.relativeTo.flatMap { $0.isEmpty ? nil : $0 }
                let period = anchor == nil ? nil : reminder.relativePeriod
                let key = ReminderKey(reminderAt: triggerAt, relativePeriod: period, relativeTo: anchor)
                try connection.execute(sql: """
                    INSERT OR IGNORE INTO task_reminders (task_local_id, reminder_at, relative_period, relative_to, notified)
                    VALUES (?, ?, ?, ?, ?)
                    """, arguments: [taskLocalId, triggerAt, period, anchor, fired.contains(key) ? 1 : 0])
            }
        }
    }

    /// Silent: replaces a task's relations with the server's. Skipped while the task has a pending edit or a queued
    /// relation change (an optimistic relation would be wiped before its op ran). Other tasks resolve to local ids
    /// when synced.
    public func replaceRelationsFromServer(
        taskLocalId: String, _ related: [String: [RelatedTaskResponse]], in held: Database? = nil
    ) throws {
        try inWrite(held) { connection in
            let dirty = try Bool.fetchOne(connection, sql: "SELECT dirty FROM tasks WHERE local_id = ?", arguments: [taskLocalId])
            let queued = try Bool.fetchOne(connection, sql: """
                SELECT EXISTS(SELECT 1 FROM outbox WHERE entity_type = 'task_relation'
                                 AND (entity_local_id = ?1 OR payload LIKE '%' || ?1 || '%'))
                """, arguments: [taskLocalId]) ?? false
            guard dirty != true, !queued else { return }
            try connection.execute(sql: "DELETE FROM task_relations WHERE task_local_id = ?", arguments: [taskLocalId])
            let now = isoNow()
            for (kind, tasks) in related {
                for other in tasks {
                    let otherLocalId = try String.fetchOne(
                        connection, sql: "SELECT local_id FROM tasks WHERE server_id = ?", arguments: [other.id]
                    )
                    try connection.execute(sql: """
                        INSERT INTO task_relations (task_local_id, other_task_local_id, other_task_server_id, relation_kind, created_at)
                        VALUES (?, ?, ?, ?, ?)
                        """, arguments: [taskLocalId, otherLocalId, other.id, kind, now])
                }
            }
        }
    }
}

extension CriaStore {
    /// Silent: fills in the local id of relations stored before their other task was. Only unresolved rows that now
    /// have a match are written, so an ordinary sync writes nothing.
    func resolveRelationsFromServer() throws {
        try database.writer.write { connection in
            try connection.execute(sql: """
                UPDATE OR IGNORE task_relations
                   SET other_task_local_id = (SELECT local_id FROM tasks WHERE server_id = other_task_server_id)
                 WHERE other_task_local_id IS NULL
                   AND other_task_server_id IN (SELECT server_id FROM tasks WHERE server_id IS NOT NULL)
                """)
        }
    }
}

/// Identity of a reminder for carrying its `notified` flag across a pull.
private struct ReminderKey: Hashable {
    let reminderAt: String?
    let relativePeriod: Int?
    let relativeTo: String?
}
