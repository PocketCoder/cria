import GRDB
import XCTest
@testable import CriaKit

/// Rows removed for good: a task goes with its comments, and nothing queued, fresh or hidden is touched.
final class HardDeleteTests: XCTestCase {
    private func addComment(_ store: CriaStore, taskLocalId: String) throws {
        try runSQL(store, """
            INSERT INTO task_comments (local_id, server_id, task_local_id, comment, updated_at, dirty, deleted)
            VALUES (?, 1, ?, 'hi', '2026-01-01T00:00:00Z', 0, 0)
            """, [UUID().uuidString, taskLocalId])
    }

    private func clean(_ store: CriaStore, id: Int = 1) throws -> String {
        let json = taskJSON(id: id, title: "T\(id)")
        return try XCTUnwrap(store.upsertTaskFromServer(try decodeFixture(TaskResponse.self, json), rawJSON: json))
    }

    func testReconcileRemovesATaskThatHasComments() throws {
        let store = try makeStore()
        try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 5)
        try addComment(store, taskLocalId: task)
        try store.removeTasksMissingOnServer(serverIds: [])
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM tasks"), 0)
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM task_comments"), 0)
    }

    func testRemovingAProjectLocallyRemovesItsTasksComments() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 5)
        try addComment(store, taskLocalId: task)
        try store.removeProjectLocally(localId: project)
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM projects"), 0)
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM task_comments"), 0)
    }

    func testPullDoesNotBringBackTasksHiddenByAProjectDelete() throws {
        let store = try makeStore()
        try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 5)
        try runSQL(store, "UPDATE tasks SET deleted = 1 WHERE local_id = ?", [task])
        let json = taskJSON(id: 5, title: "Back?")
        XCTAssertNil(try store.upsertTaskFromServer(try decodeFixture(TaskResponse.self, json), rawJSON: json))
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM tasks WHERE deleted = 1"), 1)
    }

    func testReconcileSkipsQueuedAndFreshlySyncedTasks() throws {
        let store = try makeStore()
        try seedProject(store)
        let gone = try clean(store, id: 1)
        let queued = try clean(store, id: 2)
        let fresh = try clean(store, id: 3)
        try store.database.writer.write { connection in
            try connection.enqueue(.task, localId: queued, operation: .update, payload: [:], at: isoNow())
        }
        try runSQL(store, "UPDATE tasks SET synced_at = '2999-01-01T00:00:00Z' WHERE local_id = ?", [fresh])
        try store.removeTasksMissingOnServer(serverIds: [], fetchedSince: "2500-01-01T00:00:00Z")
        let left = try store.database.writer.read { try String.fetchAll($0, sql: "SELECT local_id FROM tasks") }
        XCTAssertFalse(left.contains(gone))
        XCTAssertTrue(left.contains(queued))
        XCTAssertTrue(left.contains(fresh))
    }
}
