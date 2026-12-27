import XCTest
@testable import CriaKit

/// An edit is never sent over a server copy that could not be read, and never lost while a conflict waits for the user.
final class PushSafetyTests: XCTestCase {
    private func drain(_ store: CriaStore, _ server: StubServer) async {
        let drainer = OutboxDrainer(api: server.api(), store: store)
        await drainer.registerStandardExecutors()
        await drainer.drain()
    }

    private func sentMethods(_ server: StubServer) -> [String] {
        server.requests.compactMap(\.httpMethod)
    }

    func testAnUnreadableServerCopyKeepsTheTaskEditQueued() async throws {
        for (status, body) in [(503, "{}"), (200, "<html>Sign in to the Wi-Fi</html>")] {
            let store = try makeStore()
            try seedProject(store)
            let local = try seedSyncedTask(store, serverId: 9, title: "Old")
            let server = StubServer()
            server.json("GET /tasks/9", body, status: status)
            server.json("POST /tasks/9", taskJSON(id: 9, title: "Mine"))
            try store.updateTask(localId: local, patch: TaskPatch(title: "Mine"))
            await drain(store, server)
            XCTAssertEqual(sentMethods(server), ["GET"], "nothing is written blind")
            XCTAssertEqual(try store.outboxRows().count, 1)
            XCTAssertTrue(try store.deadLetters().isEmpty)
            XCTAssertEqual(try store.task(localId: local)?.title, "Mine")
        }
    }

    func testAnUnreadableServerCopyKeepsProjectAndLabelEditsQueued() async throws {
        let store = try makeStore()
        let project = try seedProject(store, serverId: 4, title: "Work")
        let server = StubServer()
        server.json("GET /projects/4", "{}", status: 500)
        server.json("GET /labels/7", "{}", status: 500)
        try store.setProjectFavorite(localId: project, isFavorite: true)
        await drain(store, server)
        XCTAssertEqual(sentMethods(server), ["GET"])
        XCTAssertEqual(try store.outboxRows().map(\.entityType), ["project"])

        try runSQL(store, "DELETE FROM outbox")
        let raw = #"{"id": 7, "title": "Home"}"#
        try store.upsertLabelFromServer(try decodeFixture(LabelResponse.self, raw), rawJSON: raw)
        let label = try XCTUnwrap(try store.labels().first)
        try store.updateLabel(localId: label.localId, title: "House", hexColor: nil)
        await drain(store, server)
        XCTAssertEqual(sentMethods(server), ["GET", "GET"])
        XCTAssertEqual(try store.outboxRows().map(\.entityType), ["label"])
    }

    func testAnEditWithAnOpenConflictSurvivesTheReconcileAndIsSentOnKeepMine() async throws {
        let store = try makeStore()
        try seedProject(store)
        let local = try seedSyncedTask(store, serverId: 9, title: "Old")
        let server = StubServer()
        let theirs = taskJSON(id: 9, title: "Theirs")
        server.json("GET /tasks/9", theirs)
        server.json("POST /tasks/9", taskJSON(id: 9, title: "Mine"))
        try store.updateTask(localId: local, patch: TaskPatch(title: "Mine"))
        await drain(store, server)
        XCTAssertEqual(try store.unresolvedConflicts().count, 1)

        try store.healOrphanedSyncFlags()
        try store.upsertTaskFromServer(try decodeFixture(TaskResponse.self, theirs), rawJSON: theirs)
        XCTAssertEqual(try store.task(localId: local)?.title, "Mine", "the pull must not decide for the user")

        for open in try store.unresolvedConflicts() { try store.resolveConflictKeepMine(id: open.id) }
        await drain(store, server)
        let post = try XCTUnwrap(server.requests.last { $0.httpMethod == "POST" })
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(post.httpBody)) as? [String: Any])
        XCTAssertEqual(body["title"] as? String, "Mine")
        XCTAssertTrue(try store.outboxRows().isEmpty)
    }

    func testProjectAndLabelEditsWithAnOpenConflictAreNotHealed() async throws {
        let store = try makeStore()
        let project = try seedProject(store, serverId: 4, title: "Work")
        let server = StubServer()
        server.json("GET /projects/4", #"{"id": 4, "title": "Theirs"}"#)
        try store.setProjectFavorite(localId: project, isFavorite: true)
        await drain(store, server)
        XCTAssertEqual(try store.unresolvedConflicts().count, 1)
        try store.healOrphanedSyncFlags()
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM projects WHERE dirty = 1"), 1)
        try runSQL(store, "UPDATE conflicts SET resolved_at = '2026-01-01T00:00:00Z'")
        try store.healOrphanedSyncFlags()
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM projects WHERE dirty = 1"), 0, "a settled conflict no longer holds it")
    }

    func testAnUnsupportedOperationIsDeadLetteredNotDropped() async throws {
        let store = try makeStore()
        let project = try seedProject(store, serverId: 4)
        try enqueueRaw(store, .project, localId: project, op: .upload)
        await drain(store, StubServer())
        XCTAssertEqual(try store.deadLetters().count, 1)

        try enqueueRaw(store, .project, localId: project, op: .update)
        try runSQL(store, "UPDATE outbox SET op = 'archive'")
        await drain(store, StubServer())
        XCTAssertEqual(try store.deadLetters().count, 2)
        XCTAssertTrue(try store.outboxRows().isEmpty)
    }
}
