import GRDB
import XCTest
@testable import CriaKit

final class UnreadFromNotificationsTests: XCTestCase {
    private func notification(_ id: Int, _ name: String, task: Int, read: Bool = false) throws -> AppNotification {
        let readAt = read ? "2026-12-20T10:00:00Z" : "0001-01-01T00:00:00Z"
        let json = #"{"id": \#(id), "name": "\#(name)", "read_at": "\#(readAt)", "notification": {"task": {"id": \#(task)}}}"#
        return try XCTUnwrap(AppNotification(try decodeFixture(JSONValue.self, json)))
    }

    private func defaults() throws -> UserDefaults {
        let suite = "unread-notifications-\(UUID().uuidString)"
        return try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    private func isUnread(_ store: CriaStore, _ localId: String) throws -> Bool {
        try store.database.writer.read { connection in
            try Bool.fetchOne(connection, sql: "SELECT is_unread FROM tasks WHERE local_id = ?", arguments: [localId]) ?? false
        }
    }

    func testFirstPollOnlySetsTheMarkThenNewCommentsMarkTasksUnread() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        try store.database.writer.write { connection in
            try connection.execute(sql: """
                INSERT INTO tasks (local_id, server_id, project_local_id, title, updated_at, dirty, deleted)
                VALUES ('a', 10, ?, 'A', '2026-01-01T00:00:00Z', 0, 0), ('b', 11, ?, 'B', '2026-01-01T00:00:00Z', 0, 0)
                """, arguments: [project, project])
        }
        let settings = try defaults()
        let first = [try notification(5, "task.comment", task: 10)]
        XCTAssertEqual(try store.applyUnread(from: first, defaults: settings), 0)
        XCTAssertFalse(try isUnread(store, "a"))

        let next = first + [
            try notification(6, "task.comment", task: 10),
            try notification(7, "task.comment", task: 11, read: true),
            try notification(8, "project.created", task: 11)
        ]
        XCTAssertEqual(try store.applyUnread(from: next, defaults: settings), 1)
        XCTAssertTrue(try isUnread(store, "a"))
        XCTAssertFalse(try isUnread(store, "b"))

        // Read since: the same notifications do not mark it again.
        _ = try store.markTaskReadLocally(localId: "a")
        XCTAssertEqual(try store.applyUnread(from: next, defaults: settings), 0)
        XCTAssertFalse(try isUnread(store, "a"))
    }
}
