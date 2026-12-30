import GRDB
import XCTest
@testable import CriaKit

/// A pull keeps reminders and relations the server does not know yet.
final class ReminderAndRelationPullTests: XCTestCase {
    private func decodeReminders(_ json: String) throws -> [TaskReminderResponse] {
        try JSONDecoder().decode([TaskReminderResponse].self, from: Data(json.utf8))
    }

    private func clean(_ store: CriaStore, id: Int = 1) throws -> String {
        let json = taskJSON(id: id, title: "T\(id)")
        return try XCTUnwrap(store.upsertTaskFromServer(try decodeFixture(TaskResponse.self, json), rawJSON: json))
    }

    private func reminderCount(_ store: CriaStore, _ taskLocalId: String) throws -> Int {
        try store.database.writer.read { connection in
            try Int.fetchOne(
                connection, sql: "SELECT COUNT(*) FROM task_reminders WHERE task_local_id = ?", arguments: [taskLocalId]
            ) ?? 0
        }
    }

    func testPullKeepsRemindersOfATaskWithPendingEdits() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let task = try store.createTask(TaskInput(title: "Dirty", projectLocalId: project))
        try runSQL(store, "INSERT INTO task_reminders (task_local_id, reminder_at, notified) VALUES (?, '2030-01-01T09:00:00Z', 0)",
                   [task.localId])
        try store.replaceRemindersFromServer(taskLocalId: task.localId, [])
        XCTAssertEqual(try reminderCount(store, task.localId), 1)
    }

    func testPullKeepsFiredFlagOfAnUnchangedReminder() throws {
        let store = try makeStore()
        try seedProject(store)
        let taskLocalId = try clean(store)
        try runSQL(store, "INSERT INTO task_reminders (task_local_id, reminder_at, notified) VALUES (?, '2026-06-10T09:00:00Z', 1)",
                   [taskLocalId])
        let reminders = try decodeFixture(TaskResponse.self, """
        {"id": 1, "project_id": 1, "title": "x", "reminders": [{"reminder": "2026-06-10T09:00:00Z"}]}
        """).reminders ?? []
        try store.replaceRemindersFromServer(taskLocalId: taskLocalId, reminders)
        let notified = try store.database.writer.read { connection in
            try Int.fetchOne(connection, sql: "SELECT notified FROM task_reminders WHERE task_local_id = ?", arguments: [taskLocalId])
        }
        XCTAssertEqual(notified, 1)
    }

    func testAPulledFixedTimeReminderStaysAbsolute() throws {
        let store = try makeStore()
        try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 1)
        let reminders = try decodeReminders(#"[{"reminder":"2026-10-13T08:00:00Z","relative_period":0,"relative_to":""}]"#)
        try store.replaceRemindersFromServer(taskLocalId: task, reminders)
        let stored = try XCTUnwrap(try store.reminders(forTask: task).first)
        XCTAssertNil(stored.relativeTo)
        XCTAssertNil(stored.relativePeriod)

        try store.removeReminder(taskLocalId: task, stored)
        XCTAssertTrue(try store.reminders(forTask: task).isEmpty)
    }

    func testAnOlderEmptyAnchorRowReadsAsAbsoluteAndCanBeRemoved() throws {
        let store = try makeStore()
        try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 1)
        try store.database.writer.write { connection in
            try connection.execute(sql: """
                INSERT INTO task_reminders (task_local_id, reminder_at, relative_period, relative_to, notified)
                VALUES (?, '2026-10-13T08:00:00Z', 0, '', 0)
                """, arguments: [task])
        }
        let stored = try XCTUnwrap(try store.reminders(forTask: task).first)
        XCTAssertNil(stored.relativeTo)
        try store.removeReminder(taskLocalId: task, stored)
        XCTAssertTrue(try store.reminders(forTask: task).isEmpty)
    }

    func testPullKeepsRelationsWhileAnOpIsQueued() throws {
        let store = try makeStore()
        try seedProject(store)
        let first = try clean(store, id: 1)
        let second = try clean(store, id: 2)
        try store.addRelation(taskLocalId: first, otherTaskLocalId: second, kind: .related)
        try runSQL(store, "UPDATE tasks SET dirty = 0")
        try store.replaceRelationsFromServer(taskLocalId: first, [:])
        let kept = try store.database.writer.read { connection in
            try Int.fetchOne(connection, sql: "SELECT COUNT(*) FROM task_relations WHERE task_local_id = ?", arguments: [first])
        }
        XCTAssertEqual(kept, 1)
    }
}
