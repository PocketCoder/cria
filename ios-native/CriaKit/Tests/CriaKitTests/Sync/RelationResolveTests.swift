import GRDB
import XCTest
@testable import CriaKit

final class RelationResolveTests: XCTestCase {
    /// A parent listed before its subtask: the link is stored unresolved and filled in by the end of the same pull.
    func testPullResolvesRelationsToTasksStoredLater() async throws {
        let store = try makeStore()
        try seedProject(store)
        let puller = Puller(api: StubServer().api(), store: store)
        let parent = """
        {"id": 1, "project_id": 1, "title": "Parent", "related_tasks": {"subtask": [{"id": 2, "title": "Child"}]}}
        """
        try await puller.storeTaskPages([Data(parent.utf8), Data(taskJSON(id: 2, title: "Child").utf8)])
        let resolved = try await store.database.writer.read { connection in
            try String.fetchOne(connection, sql: """
                SELECT t.title FROM task_relations r JOIN tasks t ON t.local_id = r.other_task_local_id
                """)
        }
        XCTAssertEqual(resolved, "Child")
        XCTAssertEqual(try outboxRows(store).count, 0)
    }
}
