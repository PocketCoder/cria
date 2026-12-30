import XCTest
@testable import CriaKit

/// A task and its parts are saved together or not at all, so trying again cannot make duplicates.
final class QuickAddSaveTests: XCTestCase {
    func testItemWithARefusedSubtaskLeavesNothingBehind() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        var item = QuickAddBatchItem(
            input: TaskInput(title: "Pack", projectLocalId: project), subtaskTitles: ["Socks", "refused"]
        )
        let parse: (String) -> QuickAddResult = { line in
            var result = parseQuickAddTask(line, options: QuickAddOptions(mode: .vikunja))
            // A subtask with no title is refused by the store.
            if line == "refused" { result.title = "" }
            return result
        }
        XCTAssertThrowsError(try store.persistQuickAddItem(item, parse: parse))
        XCTAssertTrue(try store.tasks(matching: TaskQuery()).isEmpty)

        item.subtaskTitles = ["Socks", " "]
        XCTAssertEqual(try store.persistQuickAddItem(item, parse: parse).map(\.title), ["Pack", "Socks"])
        XCTAssertEqual(Set(try store.tasks(matching: TaskQuery()).map(\.title)), ["Pack", "Socks"])
    }

    /// The labels, reminders and people belong to the task: when one cannot be saved, no task is left without it.
    func testAFailedPartSavesNothing() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        try runSQL(store, """
            CREATE TRIGGER refuse BEFORE INSERT ON outbox WHEN NEW.entity_type = 'task_assignee'
            BEGIN SELECT RAISE(ABORT, 'refused'); END
            """)
        XCTAssertThrowsError(try store.persistQuickAdd(
            TaskInput(title: "Pack", projectLocalId: project), labelTitles: ["trip"], assigneeUsernames: ["sam"]
        ))
        XCTAssertTrue(try store.tasks(matching: TaskQuery()).isEmpty)
        XCTAssertTrue(try store.labels().isEmpty)
        XCTAssertEqual(try store.outboxCount(), 0)
    }
}
