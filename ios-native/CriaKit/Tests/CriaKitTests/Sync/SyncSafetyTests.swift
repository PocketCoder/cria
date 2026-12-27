import XCTest
@testable import CriaKit

private final class Clock: @unchecked Sendable {
    private let lock = NSLock()
    private var date = Date()
    var now: Date { lock.withLock { date } }
    func advance(_ seconds: TimeInterval) { lock.withLock { date += seconds } }
}

private final class Count: @unchecked Sendable {
    private let lock = NSLock()
    private var number = 0
    @discardableResult func next() -> Int { lock.withLock { number += 1; return number } }
    var value: Int { lock.withLock { number } }
}

/// Faults that lost an edit, sent it twice, or held everything else back.
final class SyncSafetyTests: XCTestCase {
    private let theirs = #"{"id":10,"project_id":1,"title":"theirs","updated":"2026-06-10T10:00:00Z"}"#

    private func drainer(_ api: ApiClient, _ store: CriaStore, _ clock: Clock = Clock()) async -> OutboxDrainer {
        let drainer = OutboxDrainer(api: api, store: store, now: { clock.now })
        await drainer.registerStandardExecutors()
        return drainer
    }

    // MARK: Conflicts

    /// A task edited here ("MY EDIT") whose server copy changed too, after the push found the conflict.
    private func conflictedTask() async throws -> (CriaStore, StubServer, String) {
        let store = try makeStore()
        try seedProject(store)
        let local = try seedSyncedTask(store, serverId: 10, title: "base")
        try store.updateTask(localId: local, patch: TaskPatch(title: "MY EDIT"))
        let server = StubServer()
        server.json("GET /tasks/10", theirs)
        server.json("GET /projects", #"[{"id":1,"title":"Inbox"}]"#)
        server.json("GET /tasks", "[\(theirs)]")
        await drainer(server.api(), store).drain()
        XCTAssertEqual(try store.unresolvedConflicts().count, 1)
        return (store, server, local)
    }

    func testAConflictedEditSurvivesTheReconcileAndKeepMineSendsIt() async throws {
        let (store, server, local) = try await conflictedTask()
        try await Puller(api: server.api(), store: store).reconcileDeletions()
        XCTAssertEqual(try store.task(localId: local)?.title, "MY EDIT")
        let open = try store.unresolvedConflicts()
        XCTAssertEqual(open.count, 1, "the pull refreshes the open conflict instead of adding another")
        try store.resolveConflictKeepMine(id: try XCTUnwrap(open.first).id)

        server.json("POST /tasks/10", #"{"id":10,"project_id":1,"title":"MY EDIT"}"#)
        await drainer(server.api(), store).drain()
        let sent = try XCTUnwrap(server.requests.last { $0.httpMethod == "POST" }?.httpBody)
        let body = try XCTUnwrap(try JSONSerialization.jsonObject(with: sent) as? [String: Any])
        XCTAssertEqual(body["title"] as? String, "MY EDIT")
        XCTAssertEqual(try store.outboxCount(), 0)
    }

    func testAConflictedEditSurvivesAnUndoneDelete() async throws {
        let (store, server, local) = try await conflictedTask()
        try store.deleteTask(localId: local, undoWindow: 60)
        XCTAssertTrue(try store.undoDeleteTask(localId: local))
        try await Puller(api: server.api(), store: store).reconcileDeletions()
        XCTAssertEqual(try store.task(localId: local)?.title, "MY EDIT")
    }

    func testUseTheirsAfterAReconcileTakesTheServersCopy() async throws {
        let (store, server, local) = try await conflictedTask()
        try await Puller(api: server.api(), store: store).reconcileDeletions()
        try store.resolveConflictUseTheirs(id: try XCTUnwrap(try store.unresolvedConflicts().first).id)
        XCTAssertEqual(try store.task(localId: local)?.title, "theirs")
        XCTAssertEqual(try store.unresolvedConflicts().count, 0)
    }

    func testAConflictHoldsOnlyItsOwnTask() async throws {
        let (store, server, local) = try await conflictedTask()
        let other = try seedSyncedTask(store, serverId: 11, title: "other")
        try store.updateTask(localId: local, patch: TaskPatch(title: "again"))
        try store.updateTask(localId: other, patch: TaskPatch(title: "unrelated"))
        server.json("GET /tasks/11", taskJSON(id: 11, projectId: 1, title: "other"))
        server.json("POST /tasks/11", #"{"id":11,"project_id":1,"title":"unrelated"}"#)
        await drainer(server.api(), store).drain()
        XCTAssertTrue(server.requests.contains { $0.httpMethod == "POST" && $0.url?.path.hasSuffix("/tasks/11") == true })
        XCTAssertFalse(server.requests.contains { $0.httpMethod == "POST" && $0.url?.path.hasSuffix("/tasks/10") == true })
        XCTAssertEqual(try store.outboxRows().map(\.entityLocalId), [local], "the conflicted task's edit still waits")
        XCTAssertEqual(try store.deadLetters().count, 0)
    }

    func testDeletingAConflictedTaskIsNotHeld() async throws {
        let (store, server, local) = try await conflictedTask()
        try store.updateTask(localId: local, patch: TaskPatch(title: "again"))
        try store.deleteTask(localId: local)
        server.json("DELETE /tasks/10", "{}")
        await drainer(server.api(), store).drain()
        XCTAssertTrue(server.requests.contains { $0.httpMethod == "DELETE" })
        XCTAssertEqual(try store.outboxCount(), 0)
    }

    // MARK: Creates whose reply is lost

    /// Serves lists from `listed` and loses the reply to the first create.
    private func lossyTransport(_ creates: Count, listed: String) -> StubTransport {
        StubTransport { request, _ in
            if request.httpMethod == "PUT" {
                if creates.next() == 1 { throw URLError(.timedOut) }
                return (201, #"{"id":99,"project_id":1,"title":"New","comment":"New"}"#, [:])
            }
            if request.url?.path.hasSuffix("/user") == true { return (200, #"{"id":7,"username":"me"}"#, [:]) }
            return (200, listed, ["x-pagination-total-pages": "1"])
        }
    }

    private func pushNewTask(listed: String) async throws -> (creates: Int, serverId: Int?) {
        let store = try makeStore()
        let project = try seedProject(store)
        try seedSyncedTask(store, serverId: 40, title: "New")
        let task = try store.createTask(TaskInput(title: "New", projectLocalId: project))
        let clock = Clock()
        let creates = Count()
        let api = ApiClient(session: FakeSession(), core: HTTPCore(transport: lossyTransport(creates, listed: listed)))
        let drainer = await drainer(api, store, clock)
        await drainer.drain()
        clock.advance(120)
        await drainer.drain()
        XCTAssertEqual(try store.outboxCount(), 0)
        return (creates.value, try store.task(localId: task.localId)?.serverId)
    }

    private func listedTask(id: Int, title: String = "New", created: Date = Date(), author: Int = 7) -> String {
        #"{"id":\#(id),"project_id":1,"title":"\#(title)","created":"\#(created.formatted(.iso8601))","created_by":{"id":\#(author)}}"#
    }

    func testALostCreateReplyIsRecoveredInsteadOfSentAgain() async throws {
        let result = try await pushNewTask(listed: "[\(listedTask(id: 50))]")
        XCTAssertEqual(result.creates, 1)
        XCTAssertEqual(result.serverId, 50)
    }

    func testACreateThatNeverArrivedIsSentAgain() async throws {
        let result = try await pushNewTask(listed: "[]")
        XCTAssertEqual(result.creates, 2)
        XCTAssertEqual(result.serverId, 99)
    }

    /// Same title, but already known here, made long before, or made by someone else.
    func testLookalikesAreNotTakenForTheLostCreate() async throws {
        let listed = [
            listedTask(id: 40), listedTask(id: 41, created: Date(timeIntervalSinceNow: -86_400)),
            listedTask(id: 42, author: 8), listedTask(id: 43, title: "Newer")
        ].joined(separator: ",")
        let result = try await pushNewTask(listed: "[\(listed)]")
        XCTAssertEqual(result.creates, 2)
        XCTAssertEqual(result.serverId, 99)
    }

    func testALostCommentReplyIsRecovered() async throws {
        let store = try makeStore()
        try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 10, title: "T")
        try store.createComment(taskLocalId: task, comment: "New")
        let clock = Clock()
        let creates = Count()
        let listed = #"[{"id":3,"comment":"New","created":"\#(isoNow())","author":{"id":7}}]"#
        let api = ApiClient(session: FakeSession(), core: HTTPCore(transport: lossyTransport(creates, listed: listed)))
        let drainer = await drainer(api, store, clock)
        await drainer.drain()
        clock.advance(120)
        await drainer.drain()
        XCTAssertEqual(creates.value, 1)
        XCTAssertEqual(try fetchInts(store, "SELECT server_id FROM task_comments"), [3])
    }

    // MARK: Pull

    func testAProjectRemovedElsewhereKeepsItsUnsyncedTasks() async throws {
        let store = try makeStore()
        let project = try seedProject(store)
        try seedSyncedTask(store, serverId: 10, title: "Synced")
        try store.createTask(TaskInput(title: "Offline task", projectLocalId: project))
        let server = StubServer()
        server.json("GET /projects", "[]")
        let puller = Puller(api: server.api(), store: store)
        try await puller.pullProjects()
        XCTAssertEqual(try store.tasks(matching: TaskQuery()).map(\.title), ["Offline task"])
        XCTAssertEqual(try store.projects().count, 1)
        // The server refuses the create, visibly, and once the user deletes the task the project goes.
        await drainer(server.api(), store).drain()
        let dead = try XCTUnwrap(try store.deadLetters().first)
        try store.discardDeadLetter(id: dead.id)
        try store.deleteTask(localId: dead.entityLocalId)
        await drainer(server.api(), store).drain()
        try await puller.pullProjects()
        XCTAssertEqual(try store.projects().count, 0)
    }

    func testAServerWithSmallPagesAndNoPageCountLosesNoTasks() async throws {
        let store = try makeStore()
        try seedProject(store)
        for id in 1...30 { try seedSyncedTask(store, serverId: id, title: "T\(id)") }
        let transport = StubTransport { request, _ in
            let items = request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems ?? []
            let page = items.first { $0.name == "page" }?.value.flatMap(Int.init) ?? 1
            let ids = Array(1...30).dropFirst((page - 1) * 20).prefix(20)
            return (200, "[" + ids.map { #"{"id":\#($0),"project_id":1,"title":"T"}"# }.joined(separator: ",") + "]", [:])
        }
        try await Puller(api: ApiClient(session: FakeSession(), core: HTTPCore(transport: transport)), store: store)
            .reconcileTaskDeletions()
        XCTAssertEqual(try store.tasks(matching: TaskQuery()).count, 30)
    }

    /// Only the open project's board is read on a normal tick; every project's when that is due.
    func testAPeriodicTickReadsOnlyTheOpenBoard() async throws {
        let store = try makeStore()
        let transport = StubTransport { request, _ in
            let path = (request.url?.path ?? "").replacingOccurrences(of: "/api/v1", with: "")
            let pages = ["x-pagination-total-pages": "1"]
            if path == "/projects" { return (200, #"[{"id":1,"title":"A"},{"id":2,"title":"B"}]"#, pages) }
            let parts = path.split(separator: "/")
            if parts.count == 3, parts[2] == "views", let project = Int(parts[1]) {
                return (200, "[\(viewJSON(id: project * 10, projectId: project, kind: "kanban", title: "K"))]", pages)
            }
            return (200, "[]", pages)
        }
        let api = ApiClient(session: FakeSession(), core: HTTPCore(transport: transport))
        let coordinator = SyncCoordinator(puller: Puller(api: api, store: store), drainer: OutboxDrainer(api: api, store: store),
                                          store: store)
        func viewReads(_ work: () async -> Void) async -> Set<String> {
            let before = transport.requests.count
            await work()
            return Set(transport.requests.dropFirst(before).compactMap { $0.url?.path }.filter { $0.hasSuffix("/views") })
        }
        let first = await viewReads { await coordinator.tick() }
        XCTAssertEqual(first.count, 2, "nothing stored yet: every project")
        let quiet = await viewReads { await coordinator.tick() }
        XCTAssertEqual(quiet, [])
        let open = try XCTUnwrap(try store.syncedProjects().first { $0.serverId == 2 }?.localId)
        await coordinator.setOpenProject(open)
        let focused = await viewReads { await coordinator.tick() }
        XCTAssertEqual(focused, ["/api/v1/projects/2/views"])
        try store.stampSync(.views, at: Date(timeIntervalSinceNow: -3600))
        let due = await viewReads { await coordinator.tick() }
        XCTAssertEqual(due.count, 2)
    }
}
