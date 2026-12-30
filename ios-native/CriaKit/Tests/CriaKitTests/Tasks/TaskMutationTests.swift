import XCTest
@testable import CriaKit

/// Subtasks, assignees and taking back a delete.
final class TaskMutationTests: XCTestCase {
    func testCreateSubtaskLinksTheNewTaskUnderItsParent() throws {
        let store = try makeStore()
        try seedProject(store)
        let parent = try seedSyncedTask(store, serverId: 5)
        let child = try store.createSubtask(parentLocalId: parent, title: "  Buy rings ")
        XCTAssertEqual(child.title, "Buy rings")
        let relations = try store.relations(forTask: parent)
        XCTAssertEqual(relations.map(\.kind), ["subtask"])
        XCTAssertEqual(relations.first?.otherTaskLocalId, child.localId)
        let ops = try store.outboxRows().map(\.entityType)
        XCTAssertEqual(ops.firstIndex(of: "task").map { $0 < (ops.firstIndex(of: "task_relation") ?? 0) }, true)
    }

    func testASubtaskAndItsLinkAreSavedTogether() throws {
        let store = try makeStore()
        try seedProject(store)
        let parent = try seedSyncedTask(store, serverId: 1, title: "Trip")
        let child = try store.createSubtask(parentLocalId: parent, title: "Pack")
        XCTAssertEqual(try store.subtaskMap()[parent], [child.localId])
        XCTAssertEqual(try outboxRows(store).map { $0["op"] as String }, ["create", "add"])
    }

    func testNestPutsSubtasksUnderTheirParent() throws {
        let store = try makeStore()
        try seedProject(store)
        let parent = try seedSyncedTask(store, serverId: 1, title: "Parent")
        let other = try seedSyncedTask(store, serverId: 2, title: "Other")
        let child = try store.createSubtask(parentLocalId: parent, title: "Child")
        let items = try store.taskItems(.project(try XCTUnwrap(try store.projects().first?.localId)))
        let nested = TaskTree.nest(items, children: try store.subtaskMap())
        let parentIndex = try XCTUnwrap(nested.firstIndex { $0.id == parent })
        XCTAssertEqual(nested[parentIndex + 1].id, child.localId)
        XCTAssertEqual(nested[parentIndex + 1].depth, 1)
        XCTAssertTrue(nested[parentIndex].hasChildren)
        XCTAssertEqual(nested.first { $0.id == other }?.depth, 0)
        XCTAssertEqual(nested.count, items.count)
    }

    func testUndoDeleteBringsBackASyncedTask() throws {
        let store = try makeStore()
        try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 5)
        try store.deleteTask(localId: task, undoWindow: 6)
        let head = try XCTUnwrap(try store.outboxRows().first)
        XCTAssertNotNil(head.nextAttemptAt, "the delete waits out the undo window")
        XCTAssertTrue(try store.undoDeleteTask(localId: task))
        XCTAssertNotNil(try store.task(localId: task))
        XCTAssertEqual(try store.outboxRows().count, 0)
        XCTAssertEqual(try countRows(store, "SELECT dirty FROM tasks WHERE local_id = ?", [task]), 0)
        XCTAssertFalse(try store.undoDeleteTask(localId: task))
    }

    func testAssigneesAddAndRemoveQueueOps() throws {
        let store = try makeStore()
        try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 5)
        try store.addAssignee(taskLocalId: task, userId: 7, username: "sam")
        XCTAssertEqual(try store.assignees(forTask: task).map(\.username), ["sam"])
        try store.removeAssignee(taskLocalId: task, userId: 7)
        XCTAssertTrue(try store.assignees(forTask: task).isEmpty)
        XCTAssertEqual(try store.outboxRows().map(\.op), ["add", "remove"])
    }

    func testUserNameDirectoryRemembersNames() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "names-\(UUID().uuidString)"))
        let directory = UserNameDirectory(defaults: defaults)
        directory.remember([(7, "Sam Smith"), (8, nil), (9, "  ")])
        XCTAssertEqual(directory.name(for: 7), "Sam Smith")
        XCTAssertNil(directory.name(for: 8))
        XCTAssertEqual(UserNameDirectory(defaults: defaults).name(for: 7), "Sam Smith", "persists")
    }
}
