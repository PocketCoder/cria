import XCTest
@testable import CriaKit

/// Helpers the app uses so a retry after a failure neither duplicates tasks nor remembers a failed check.
final class RetrySafetyTests: XCTestCase {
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

    func testTimeTrackingCheckThrowsWhenTheServerFails() async throws {
        let server = StubServer()
        server.json("GET /info", "{}", status: 503)
        let api = server.api(version: .apiV2)
        do {
            _ = try await api.checkTimeTracking()
            XCTFail("a failed check must throw")
        } catch {}
        server.json("GET /info", #"{"version": "v2.7.0", "enabled_pro_features": ["time_tracking"]}"#)
        let supported = try await api.checkTimeTracking()
        XCTAssertTrue(supported)
    }

    func testAttributeTextDecodesAmpersandsOnce() {
        XCTAssertEqual(HTMLAttributeText.decode("https://example.org/a.png?w=1&amp;h=2"), "https://example.org/a.png?w=1&h=2")
        XCTAssertEqual(HTMLAttributeText.decode("?q=&amp;lt;"), "?q=&lt;")
    }
}
