import XCTest
@testable import CriaKit

/// `hasPulledTasks`: what lets the empty states trust an empty list.
final class FirstPullTests: XCTestCase {
    func testAFreshDatabaseHasNotPulled() throws {
        XCTAssertFalse(try makeStore().hasPulledTasks())
    }

    func testAProjectAloneIsNotATaskPull() throws {
        let store = try makeStore()
        try seedProject(store)
        XCTAssertFalse(try store.hasPulledTasks())
    }

    func testTheWatermarkCounts() throws {
        let store = try makeStore()
        try store.stampSync(.tasks)
        XCTAssertTrue(try store.hasPulledTasks())
    }

    func testASyncedTaskCountsWithoutAWatermark() throws {
        let store = try makeStore()
        try seedProject(store)
        try seedSyncedTask(store, serverId: 7)
        XCTAssertTrue(try store.hasPulledTasks())
    }

    func testALocalOnlyTaskDoesNotCount() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        _ = try store.createTask(TaskInput(title: "Offline", projectLocalId: project))
        XCTAssertFalse(try store.hasPulledTasks())
    }
}
