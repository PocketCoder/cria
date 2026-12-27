import XCTest
@testable import CriaKit

/// A pull carries on past a part it cannot fetch or read, and says so.
final class SyncIssuesTests: XCTestCase {
    private func makePuller() throws -> (Puller, CriaStore, StubServer) {
        let store = try makeStore()
        try seedProject(store, serverId: 1, title: "One")
        try seedProject(store, serverId: 2, title: "Two")
        let server = StubServer()
        return (Puller(api: server.api(), store: store), store, server)
    }

    private let board = #"[{"id": 10, "title": "Board", "project_id": 2, "view_kind": "kanban", "position": 1}]"#

    func testAFailedProjectIsReportedAndTheRestStillArrive() async throws {
        let (puller, store, server) = try makePuller()
        server.json("GET /projects/1/views", #"{"message": "database is down"}"#, status: 500)
        server.json("GET /projects/2/views", board)
        server.json("GET /projects/2/views/10/buckets", "{}", status: 500)
        let count = try await puller.pullAllViews()
        XCTAssertEqual(count, 1)
        XCTAssertEqual(puller.issues.takeMessages(), ["Could not refresh the views of a project. database is down"])
        XCTAssertTrue(puller.issues.takeMessages().isEmpty, "taken once")
        try await puller.pullAllBuckets()
        XCTAssertEqual(puller.issues.takeMessages().count, 1)
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM project_views"), 1)
    }

    func testAProjectThatIsGoneOrNoLongerSharedIsNotReported() async throws {
        let (puller, _, server) = try makePuller()
        server.json("GET /projects/1/views", "{}", status: 403)
        server.json("GET /projects/2/views", "{}", status: 404)
        try await puller.pullAllViews()
        XCTAssertTrue(puller.issues.takeMessages().isEmpty)
    }

    func testAnUnreadableTaskIsReportedAndTheOthersAreStored() async throws {
        let (puller, store, server) = try makePuller()
        server.json("GET /tasks", "[{\"id\": \"not a number\"}, \(taskJSON(id: 5, title: "Fine"))]")
        try await puller.pullAllTasks()
        XCTAssertEqual(puller.issues.takeMessages(), ["Could not read 1 task from the server."])
        XCTAssertEqual(try store.tasks(matching: TaskQuery()).map(\.title), ["Fine"])
    }

    func testTheSyncStatusCarriesTheGaps() async throws {
        let (puller, store, server) = try makePuller()
        for list in ["projects", "labels", "tasks"] { server.json("GET /\(list)", "[]") }
        server.json("GET /projects", #"[{"id": 1, "title": "One"}, {"id": 2, "title": "Two"}]"#)
        server.json("GET /projects/1/views", "{}", status: 500)
        server.json("GET /projects/2/views", "[]")
        let coordinator = SyncCoordinator(puller: puller, drainer: OutboxDrainer(api: server.api(), store: store), store: store)
        await coordinator.forceSync()
        let errors = coordinator.status.current.errors
        XCTAssertEqual(errors.map(\.step), ["Fetching views…"])
        XCTAssertTrue(errors.first?.message.hasPrefix("Could not refresh the views of a project.") == true)

        server.json("GET /projects/1/views", "[]")
        await coordinator.forceSync()
        XCTAssertTrue(coordinator.status.current.errors.isEmpty)
    }
}
