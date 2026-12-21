import XCTest
@testable import CriaKit

final class ArchivedProjectTests: XCTestCase {
    func testTaskChangesInAnArchivedProjectAreRefusedAndNotQueued() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let task = try store.createTask(TaskInput(title: "Old", projectLocalId: project))
        try runSQL(store, "UPDATE projects SET is_archived = 1 WHERE local_id = ?", [project])
        let queued = try countRows(store, "SELECT COUNT(*) FROM outbox")

        XCTAssertThrowsError(try store.updateTask(localId: task.localId, patch: TaskPatch(title: "New"))) { error in
            XCTAssertEqual(error as? CriaStoreError, .projectArchived)
        }
        XCTAssertThrowsError(try store.createTask(TaskInput(title: "Another", projectLocalId: project)))
        XCTAssertThrowsError(try store.addReminder(taskLocalId: task.localId, ReminderInput(triggerAt: "2030-01-01T09:00:00Z")))
        XCTAssertEqual(try countRows(store, "SELECT COUNT(*) FROM outbox"), queued)
        XCTAssertEqual(try store.tasks(matching: TaskQuery()).map(\.title), ["Old"])
    }

    func testAnArchivedProjectCanStillBeUnarchived() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        try runSQL(store, "UPDATE projects SET is_archived = 1 WHERE local_id = ?", [project])
        XCTAssertNoThrow(try store.updateProject(localId: project, patch: ProjectPatch(isArchived: false)))
    }
}
