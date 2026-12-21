import XCTest
@testable import CriaKit

/// Undo puts back what an action changed as a side effect: the completion time, reset subtasks, renumbered cards.
final class TaskUndoRestoreTests: XCTestCase {
    override func tearDown() {
        CriaRules.current = .standard
        super.tearDown()
    }

    func testUndoingAReopenRestoresTheOriginalCompletionTime() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let task = try store.createTask(TaskInput(title: "a", projectLocalId: project)).localId
        var done = TaskPatch(done: true)
        done.doneAt = "2026-03-01T09:00:00Z"
        _ = try store.updateTask(localId: task, patch: done)

        let step = try store.updateTaskUndoable(localId: task, patch: TaskPatch(done: false))
        XCTAssertNil(try store.task(localId: task)?.doneAt)
        try store.undo(step)
        let restored = try store.task(localId: task)
        XCTAssertEqual(restored?.done, true)
        XCTAssertEqual(restored?.doneAt, "2026-03-01T09:00:00Z")
    }

    func testUndoingARepeatingCompletionMarksResetSubtasksDoneAgain() throws {
        CriaRules.current = CriaRules(nextWeekWeekday: nil, weekendWeekday: 7, resetsSubtasksOnRepeat: true)
        let store = try makeStore()
        try seedProject(store)
        let parent = try seedSyncedTask(store, serverId: 1, title: "Weekly shop")
        var repeating = TaskPatch()
        repeating.repeatAfter = 604_800
        _ = try store.updateTask(localId: parent, patch: repeating)
        let child = try store.createSubtask(parentLocalId: parent, title: "Milk").localId
        var childDone = TaskPatch(done: true)
        childDone.doneAt = "2026-03-02T10:00:00Z"
        _ = try store.updateTask(localId: child, patch: childDone)

        let step = try store.updateTaskUndoable(localId: parent, patch: TaskPatch(done: true))
        XCTAssertEqual(try store.task(localId: child)?.done, false)
        try store.undo(step)
        XCTAssertEqual(try store.task(localId: child)?.done, true)
        XCTAssertEqual(try store.task(localId: child)?.doneAt, "2026-03-02T10:00:00Z")
        XCTAssertEqual(try store.task(localId: parent)?.done, false)
    }

    func testUndoingADropThatRenumberedAColumnRestoresEveryPosition() throws {
        let store = try makeStore()
        let kanban = try seedKanban(store, projectServerId: 1, viewServerId: 10)
        _ = try seedBucket(store, serverId: 500, viewServerId: 10, title: "Todo", position: 0)
        let doing = try seedBucket(store, serverId: 501, viewServerId: 10, title: "Doing", position: 1)
        let moved = try seedSyncedTask(store, serverId: 1, title: "Moved")
        let first = try seedSyncedTask(store, serverId: 2, title: "First")
        let second = try seedSyncedTask(store, serverId: 3, title: "Second")
        // Equal positions leave no room between them, so the drop renumbers the column.
        try store.setTaskBucket(taskLocalId: first, viewLocalId: kanban.view, bucketLocalId: doing, position: 5)
        try store.setTaskBucket(taskLocalId: second, viewLocalId: kanban.view, bucketLocalId: doing, position: 5)
        let columns = try store.kanbanColumns(viewLocalId: kanban.view)

        let (result, step) = try store.moveCardUndoable(
            taskLocalId: moved, viewLocalId: kanban.view, source: columns[0], target: columns[1],
            orderedIds: [first, moved, second]
        )
        XCTAssertEqual(result, .moved)
        let undo = try XCTUnwrap(step)
        XCTAssertEqual(Set(undo.positionRestores.map(\.taskLocalId)), [first, second])
        try store.undo(undo)

        let after = try store.kanbanColumns(viewLocalId: kanban.view)
        XCTAssertEqual(after[1].positions[first], 5)
        XCTAssertEqual(after[1].positions[second], 5)
        XCTAssertEqual(after[0].tasks.map(\.localId), [moved])
    }

    func testAStepSavedWithoutPositionRestoresStillDecodes() throws {
        let json = #"{"message":"m","entries":[],"bucketMoves":[],"labelToggles":[],"deletedLocalIds":["x"]}"#
        let step = try JSONDecoder().decode(TaskUndoStep.self, from: Data(json.utf8))
        XCTAssertEqual(step.deletedLocalIds, ["x"])
        XCTAssertTrue(step.positionRestores.isEmpty)
    }
}
