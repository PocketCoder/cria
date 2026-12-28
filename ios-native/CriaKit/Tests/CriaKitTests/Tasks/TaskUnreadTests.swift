import GRDB
import XCTest
@testable import CriaKit

final class TaskUnreadTests: XCTestCase {
    override func setUp() {
        super.setUp()
        UnreadExpandSupport.shared.reset()
    }

    private func makePuller() throws -> (Puller, CriaStore, StubServer) {
        let store = try makeStore()
        try seedProject(store)
        let server = StubServer()
        return (Puller(api: server.api(), store: store), store, server)
    }

    private func unreadFlags(_ store: CriaStore) throws -> [String: Bool] {
        let tasks = try store.tasks(matching: TaskQuery())
        return Dictionary(uniqueKeysWithValues: tasks.map { ($0.title, $0.isUnread) })
    }

    func testPullAsksForUnreadAndAMissingFlagMeansRead() async throws {
        let (puller, store, server) = try makePuller()
        server.json("GET /tasks", """
            [{"id": 1, "project_id": 1, "title": "A", "is_unread": true},
             {"id": 2, "project_id": 1, "title": "B"}]
            """)
        try await puller.pullAllTasks()
        let query = try XCTUnwrap(server.requests.last?.url?.query)
        XCTAssertTrue(query.contains("expand=is_unread"), query)
        XCTAssertEqual(try unreadFlags(store), ["A": true, "B": false])

        // Read elsewhere: the next list leaves the flag out, which clears it here.
        server.json("GET /tasks", #"[{"id": 1, "project_id": 1, "title": "A"}]"#)
        try await puller.reconcileTaskDeletions()
        XCTAssertEqual(try unreadFlags(store)["A"], false)
    }

    func testServerThatRefusesTheExpandIsAskedWithoutIt() async throws {
        let (puller, store, server) = try makePuller()
        server.route("GET /tasks",
                     .init(status: 400, body: #"{"code": 2002, "message": "Expand must be one of"}"#),
                     .init(status: 200, body: #"[{"id": 1, "project_id": 1, "title": "A"}]"#,
                           headers: ["x-pagination-total-pages": "1"]))
        try await puller.pullAllTasks()
        XCTAssertEqual(try store.tasks(matching: TaskQuery()).count, 1)
        let last = try XCTUnwrap(server.requests.last?.url?.query ?? "")
        XCTAssertFalse(last.contains("is_unread"), last)
        try await puller.pullAllTasks()
        XCTAssertFalse((server.requests.last?.url?.query ?? "").contains("is_unread"))
    }

    func testFlagIsStoredOnARowWithAPendingEdit() async throws {
        let (puller, store, server) = try makePuller()
        server.json("GET /tasks", #"[{"id": 1, "project_id": 1, "title": "A"}]"#)
        try await puller.pullAllTasks()
        try runSQL(store, "UPDATE tasks SET dirty = 1")
        server.json("GET /tasks", #"[{"id": 1, "project_id": 1, "title": "A", "is_unread": true}]"#)
        try await puller.reconcileTaskDeletions()
        XCTAssertEqual(try unreadFlags(store)["A"], true)
    }

    func testMarkReadClearsLocallyAndListsUnreadTasks() async throws {
        let (puller, store, server) = try makePuller()
        server.json("GET /tasks", """
            [{"id": 1, "project_id": 1, "title": "A", "is_unread": true},
             {"id": 2, "project_id": 1, "title": "B"}]
            """)
        try await puller.pullAllTasks()
        XCTAssertEqual(try store.taskItems(.unread).map(\.task.title), ["A"])
        XCTAssertEqual(try store.unreadTaskCount(), 1)

        let task = try XCTUnwrap(try store.tasks(matching: TaskQuery()).first { $0.title == "A" })
        XCTAssertEqual(try store.markTaskReadLocally(localId: task.localId), 1)
        XCTAssertNil(try store.markTaskReadLocally(localId: task.localId), "nothing to send twice")
        XCTAssertTrue(try store.taskItems(.unread).isEmpty)
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM outbox"), 0)
    }

    func testMarkReadRoute() async throws {
        let server = StubServer()
        server.json("POST /tasks/5/read", #"{"message": "success"}"#)
        try await server.api().markTaskRead(serverId: 5)
        server.json("PUT /tasks/5/read", #"{"message": "success"}"#)
        try await server.api(version: .apiV2).markTaskRead(serverId: 5)
        XCTAssertEqual(server.requests.map(\.httpMethod), ["POST", "PUT"])
    }

    func testUnreadViewKey() {
        XCTAssertEqual(DisplayViewKey.taskList(.unread), .unread)
        XCTAssertEqual(DisplayViewKey.unread.kind, .unread)
    }
}
