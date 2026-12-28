import XCTest
@testable import CriaKit

final class TimeEntryDraftTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_798_200_000)

    func testProblems() {
        let start = now.addingTimeInterval(-3600)
        XCTAssertNil(TimeEntryDraft(taskId: 1, start: start, end: now).problem(now: now))
        XCTAssertNil(TimeEntryDraft(taskId: 1, start: start, end: nil).problem(now: now))
        XCTAssertNotNil(TimeEntryDraft(taskId: 1, start: now, end: start).problem(now: now))
        XCTAssertNotNil(TimeEntryDraft(taskId: 1, start: now.addingTimeInterval(60), end: nil).problem(now: now))
        XCTAssertNotNil(TimeEntryDraft(taskId: 1, start: start, end: now.addingTimeInterval(3600)).problem(now: now))
    }

    func testEndingNowLastsTheGivenMinutes() {
        let draft = TimeEntryDraft.ending(now: now, minutes: 45, taskId: 3)
        XCTAssertEqual(draft.end.map { $0.timeIntervalSince(draft.start) }, 45 * 60)
        XCTAssertLessThanOrEqual(draft.end ?? .distantFuture, now)
    }

    func testEditingAnEntryKeepsItsFields() throws {
        let entry = TimeEntry(id: 4, taskId: 9, startTime: "2026-12-21T09:00:00Z", endTime: "2026-12-21T10:30:00Z",
                              comment: "Review")
        let draft = try XCTUnwrap(TimeEntryDraft(editing: entry, taskId: 1))
        XCTAssertEqual(draft.taskId, 9)
        XCTAssertEqual(draft.end.map { $0.timeIntervalSince(draft.start) }, 5400)
        XCTAssertEqual(draft.comment, "Review")
    }

    func testCreateAndUpdateSendWholeBodies() async throws {
        let server = StubServer()
        let reply = #"{"id": 8, "task_id": 9, "start_time": "2026-12-21T09:00:00Z", "end_time": "2026-12-21T10:00:00Z"}"#
        server.json("POST /time-entries", reply)
        server.json("PUT /time-entries/8", reply)
        let api = server.api(version: .apiV2)
        let start = try XCTUnwrap(DueDates.parse("2026-12-21T09:00:00Z"))
        let draft = TimeEntryDraft(taskId: 9, start: start, end: start.addingTimeInterval(3600), comment: " Notes ")
        _ = try await api.createTimeEntry(draft)
        _ = try await api.updateTimeEntry(id: 8, draft)
        let update = try XCTUnwrap(server.requests.first { $0.httpMethod == "PUT" })
        XCTAssertTrue(update.url?.path.hasSuffix("/time-entries/8") == true)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(update.httpBody)) as? [String: Any])
        XCTAssertEqual(object["task_id"] as? Int, 9)
        XCTAssertEqual(object["start_time"] as? String, "2026-12-21T09:00:00Z")
        XCTAssertEqual(object["end_time"] as? String, "2026-12-21T10:00:00Z")
        XCTAssertEqual(object["comment"] as? String, "Notes")
        XCTAssertTrue(server.requests.contains { $0.httpMethod == "POST" && $0.url?.path.hasSuffix("/time-entries") == true })
    }
}
