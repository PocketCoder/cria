import GRDB
import XCTest
@testable import CriaKit

private final class CountingExecutor: OutboxExecutor, @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var runs: Int { lock.withLock { count } }

    func execute(_ op: OutboxRow, api: ApiClient, store: CriaStore) async throws {
        lock.withLock { count += 1 }
        try await Task.sleep(nanoseconds: 50_000_000)
    }
}

/// Operations that must not hold up the queue.
final class QueueStallTests: XCTestCase {
    func testLinkOpForADeletedTaskFinishesAsANoOp() async throws {
        let store = try makeStore()
        try await store.database.writer.write { connection in
            try connection.enqueue(
                .taskLabel, localId: "gone:label", operation: .create,
                payload: ["task_local_id": "gone", "label_local_id": "label"], at: isoNow()
            )
        }
        let head = try XCTUnwrap(store.outboxRows().first)
        let api = ApiClient(session: FakeSession(), core: HTTPCore(transport: StubTransport { _, _ in (500, "{}", [:]) }))
        try await TaskLinkExecutor().execute(head, api: api, store: store)
    }

    func testOverlappingDrainsShareOneRun() async throws {
        let store = try makeStore()
        try await store.database.writer.write { connection in
            try connection.enqueue(.task, localId: "t1", operation: .create, payload: [:], at: isoNow())
        }
        let executor = CountingExecutor()
        let api = ApiClient(session: FakeSession(), core: HTTPCore(transport: StubTransport { _, _ in (200, "{}", [:]) }))
        let drainer = OutboxDrainer(api: api, store: store, executors: ["task": executor])
        async let first: Void = drainer.drain()
        async let second: Void = drainer.drain()
        _ = await (first, second)
        XCTAssertEqual(executor.runs, 1)
        XCTAssertEqual(try store.outboxRows().count, 0)
    }
}
