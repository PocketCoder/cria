import XCTest
@testable import CriaKit

final class TimeEntriesTests: XCTestCase {
    private let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func testDecodesARunningEntryAndANullEnd() throws {
        let json = """
            {"id": 4, "task_id": 9, "project_id": 0, "start_time": "2026-12-21T09:00:00Z", "end_time": null,
             "comment": "", "user": {"id": 2, "username": "me"}, "task": {"id": 9, "title": "Write"}}
            """
        let entry = try JSONDecoder().decode(TimeEntry.self, from: Data(json.utf8))
        XCTAssertTrue(entry.isRunning)
        XCTAssertEqual(entry.user?.id, 2)
        XCTAssertEqual(entry.taskTitle, "Write")
        let now = try XCTUnwrap(DueDates.parse("2026-12-21T09:42:10Z"))
        XCTAssertEqual(TimeTotals.clock(entry.duration(now: now)), "0:42:10")
    }

    func testTodayCountsOnlyTodaysShare() throws {
        let entries = [
            TimeEntry(id: 1, taskId: 1, startTime: "2026-12-20T23:30:00Z", endTime: "2026-12-21T00:30:00Z"),
            TimeEntry(id: 2, taskId: 1, startTime: "2026-12-21T10:00:00Z", endTime: "2026-12-21T11:05:00Z"),
            TimeEntry(id: 3, taskId: 1, startTime: "2026-12-21T12:00:00Z", endTime: nil)
        ]
        let now = try XCTUnwrap(DueDates.parse("2026-12-21T12:10:00Z"))
        XCTAssertEqual(TimeTotals.short(TimeTotals.today(entries, now: now, calendar: utc)), "1h 45m")
        XCTAssertEqual(TimeTotals.short(TimeTotals.total(entries, now: now)), "2h 15m")
        XCTAssertEqual(TimeTotals.short(59), "0m")
    }

    func testTimerRoutesAndFeatureCheck() async throws {
        let server = StubServer()
        server.json("GET /info", #"{"version": "v2.7.0", "enabled_pro_features": ["time_tracking"]}"#)
        server.json("POST /time-entries", #"{"id": 5, "task_id": 9, "start_time": "2026-12-21T09:00:00Z", "end_time": null}"#)
        server.json("POST /time-entries/timer/stop", #"{"message": "Not Found"}"#, status: 404)
        server.json("GET /time-entries", """
            {"items": [{"id": 6, "task_id": 1, "start_time": "2026-12-21T09:00:00Z", "end_time": null, "user": {"id": 3}},
                       {"id": 7, "task_id": 2, "start_time": "2026-12-21T09:00:00Z", "end_time": null, "user": {"id": 2}}],
             "total_pages": 1}
            """)
        let api = server.api(version: .apiV2)
        let supported = await api.supportsTimeTracking()
        XCTAssertTrue(supported)
        let started = try await api.startTimer(taskServerId: 9)
        XCTAssertTrue(started.isRunning)
        let stopped = try await api.stopTimer()
        XCTAssertNil(stopped)
        let running = try await api.runningTimer(userId: 2)
        XCTAssertEqual(running?.id, 7)
        let create = server.requests.first { $0.url?.path.hasSuffix("/time-entries") == true && $0.httpMethod == "POST" }
        let body = try XCTUnwrap(create?.httpBody)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(object["task_id"] as? Int, 9)
        XCTAssertNil(object["end_time"])
    }

    func testNoTimeTrackingOnV1OrWithoutTheFeature() async {
        let server = StubServer()
        server.json("GET /info", #"{"version": "v2.7.0", "enabled_pro_features": []}"#)
        let withoutFeature = await server.api(version: .apiV2).supportsTimeTracking()
        XCTAssertFalse(withoutFeature)
        server.json("GET /info", #"{"version": "v2.7.0", "enabled_pro_features": ["time_tracking"]}"#)
        let onV1 = await server.api(version: .apiV1).supportsTimeTracking()
        XCTAssertFalse(onV1)
    }
}
