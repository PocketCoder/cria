import GRDB
import XCTest
@testable import CriaKit

/// Recording a create while the row was edited, or pulled, in the meantime.
final class CreateInFlightTests: XCTestCase {
    func testCreateKeepsServerIdAndDirtyWhenEditedInFlight() throws {
        let store = try makeStore()
        try seedProject(store, serverId: 4, title: "Edited")
        try runSQL(store, "UPDATE projects SET server_id = NULL, dirty = 1, updated_at = 'edited'")
        let localId = try XCTUnwrap(store.projects().first?.localId)
        try store.markCreated(table: "projects", localId: localId, serverId: 9, updatedAt: "server",
                              onlyIfUnchangedSince: "older", announcing: .projects)
        let row = try store.database.writer.read { try Row.fetchOne($0, sql: "SELECT server_id, dirty, updated_at FROM projects") }
        XCTAssertEqual(row?["server_id"] as Int?, 9)
        XCTAssertEqual(row?["dirty"] as Bool?, true)
        XCTAssertEqual(row?["updated_at"] as String?, "edited")
    }

    func testCreateClearsDirtyWhenUnchanged() throws {
        let store = try makeStore()
        try seedProject(store, serverId: 4, title: "Plain")
        try runSQL(store, "UPDATE projects SET server_id = NULL, dirty = 1, updated_at = 'same'")
        let localId = try XCTUnwrap(store.projects().first?.localId)
        try store.markCreated(table: "projects", localId: localId, serverId: 9, updatedAt: "server",
                              onlyIfUnchangedSince: "same", announcing: .projects)
        let row = try store.database.writer.read { try Row.fetchOne($0, sql: "SELECT server_id, dirty FROM projects") }
        XCTAssertEqual(row?["server_id"] as Int?, 9)
        XCTAssertEqual(row?["dirty"] as Bool?, false)
    }

    func testTaskStaysDirtyWhenAnotherOpIsQueued() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let task = try store.createTask(TaskInput(title: "Busy", projectLocalId: project))
        let ops = try outboxRows(store)
        XCTAssertEqual(ops.count, 1)
        try store.database.writer.write { connection in
            try connection.enqueue(.task, localId: task.localId, operation: .update, payload: [:], at: isoNow())
        }
        let firstOp = try XCTUnwrap(store.outboxRows().first).id
        try store.markTaskSynced(localId: task.localId, serverId: 5, updatedAt: "server", lastSynced: "{}", opId: firstOp)
        let row = try store.database.writer.read { try Row.fetchOne($0, sql: "SELECT dirty, last_synced, server_id FROM tasks") }
        XCTAssertEqual(row?["dirty"] as Bool?, true)
        XCTAssertEqual(row?["last_synced"] as String?, "{}")
        XCTAssertEqual(row?["server_id"] as Int?, 5)
    }

    /// The CI flake in `testTheBusKicksTheNextDrainAfterADeadLetter`: a pull stored the task the create had just
    /// made before the push recorded its server id, so recording it failed the UNIQUE index.
    func testMarkSyncedReplacesTheCopyAPullStoredMidCreate() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let task = try store.createTask(TaskInput(title: "Mine", projectLocalId: project))
        let json = taskJSON(id: 101, title: "Mine")
        let copy = try XCTUnwrap(try store.upsertTaskFromServer(try decodeFixture(TaskResponse.self, json), rawJSON: json))
        XCTAssertNotEqual(copy, task.localId)
        try store.markTaskSynced(localId: task.localId, serverId: 101, updatedAt: nil)
        let rows = try store.database.writer.read { try Row.fetchAll($0, sql: "SELECT local_id, server_id FROM tasks") }
        XCTAssertEqual(rows.map { $0["local_id"] as String }, [task.localId])
        XCTAssertEqual(rows.first?["server_id"] as Int?, 101)
    }
}
