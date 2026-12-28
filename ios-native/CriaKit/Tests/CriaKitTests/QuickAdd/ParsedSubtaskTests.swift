import XCTest
@testable import CriaKit

/// Subtasks typed with Quick Add Magic, from a task's detail and from quick add's subtask lines.
final class ParsedSubtaskTests: XCTestCase {
    func testTypedSubtaskTakesDatePriorityAndLabels() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let parent = try store.createTask(TaskInput(title: "Wedding", projectLocalId: project))
        let child = try store.createSubtask(parentLocalId: parent.localId, parsed: parseQuickAddTask("Book florist tomorrow !3 *flowers"))
        XCTAssertEqual(child.title, "Book florist")
        XCTAssertNotNil(child.dueDate)
        XCTAssertEqual(child.priority, 3)
        XCTAssertEqual(child.projectLocalId, project)
        XCTAssertEqual(try store.labels(forTask: child.localId).map(\.title), ["flowers"])
        let subtasks = try store.relations(forTask: parent.localId).filter { $0.kind == "subtask" }
        XCTAssertEqual(subtasks.map(\.otherTitle), ["Book florist"])
    }

    func testTypedProjectMovesTheSubtask() throws {
        let store = try makeStore()
        let inbox = try seedProject(store)
        let home = try seedProject(store, serverId: 2, title: "Home")
        let parent = try store.createTask(TaskInput(title: "Move", projectLocalId: inbox))
        let child = try store.createSubtask(parentLocalId: parent.localId, parsed: parseQuickAddTask("Pack boxes +Home"))
        XCTAssertEqual(child.title, "Pack boxes")
        XCTAssertEqual(child.projectLocalId, home)
    }

    func testUnknownProjectKeepsTheParentsProject() throws {
        let store = try makeStore()
        let inbox = try seedProject(store)
        let parent = try store.createTask(TaskInput(title: "Move", projectLocalId: inbox))
        let child = try store.createSubtask(parentLocalId: parent.localId, parsed: parseQuickAddTask("Pack boxes +Nowhere"))
        XCTAssertEqual(child.projectLocalId, inbox)
    }

    func testQuickAddSubtaskLinesAreParsed() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let item = QuickAddBatchItem(input: TaskInput(title: "Pack", projectLocalId: project), subtaskTitles: ["Socks !2"])
        let created = try store.persistQuickAddBatch([item]) { parseQuickAddTask($0) }
        XCTAssertEqual(created.map(\.title), ["Pack", "Socks"])
        XCTAssertEqual(created[1].priority, 2)
    }

    /// The Kanban add row, the Mac menu bar and Siri: a parsed line with a fallback due date.
    func testParsedTaskUsesTheFallbackDueOnlyWithoutOne() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let fallback = "2021-06-24T00:00:00Z"
        let plain = try store.createTask(parsed: parseQuickAddTask("Milk !2"), projectLocalId: project, dueDate: fallback)
        XCTAssertEqual(plain.title, "Milk")
        XCTAssertEqual(plain.priority, 2)
        XCTAssertEqual(plain.dueDate, fallback)
        let dated = try store.createTask(parsed: parseQuickAddTask("Bins tomorrow"), projectLocalId: project, dueDate: fallback)
        XCTAssertNotEqual(dated.dueDate, fallback)
        XCTAssertThrowsError(try store.createTask(parsed: parseQuickAddTask("  "), projectLocalId: project))
    }

    func testLineParsingReadsTheDeviceSettings() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "QuickAddLineTests"))
        defaults.removePersistentDomain(forName: "QuickAddLineTests")
        defaults.set(QuickAddMagicMode.todoist.rawValue, forKey: quickAddMagicModeKey)
        XCTAssertEqual(parseQuickAddLine("Milk #Shopping", defaults: defaults).projectTitle, "Shopping")
    }
}
