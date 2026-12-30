import XCTest
@testable import CriaKit

final class TaskDateTextTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
        calendar.locale = Locale(identifier: "en_GB")
        return calendar
    }

    // Wed 27 May 2026, 10:00 in London (UTC+1).
    private var now: Date { DueDates.parse("2026-05-27T09:00:00Z") ?? Date() }

    private func due(_ iso: String, end: String? = nil, done: Bool = false) -> String {
        TaskDateText.due(iso, end: end, done: done, now: now, calendar: calendar)
    }

    private func start(_ iso: String) -> String { TaskDateText.start(iso, now: now, calendar: calendar) }

    private func summary(due: String? = nil, start: String? = nil, end: String? = nil) -> String {
        TaskDateText.summary(due: due, start: start, end: end, now: now, calendar: calendar)
    }

    func testDueSaysDue() {
        XCTAssertEqual(due("2026-05-28T08:00:00Z"), "Due tomorrow, 09:00")
        XCTAssertEqual(due("2026-05-27T00:00:00Z"), "Due today")
        XCTAssertEqual(due("2026-05-29T00:00:00Z"), "Due Friday")
        XCTAssertEqual(due("2026-06-20T00:00:00Z"), "Due 20 Jun")
        XCTAssertEqual(due("2026-05-27T07:00:00Z"), "Due today, 08:00", "a time gone by today still falls under Today")
    }

    func testOverdueOnlyFromTheNextDayAndNotWhenDone() {
        XCTAssertEqual(due("2026-05-26T08:00:00Z"), "Overdue, yesterday")
        XCTAssertEqual(due("2026-05-10T00:00:00Z"), "Overdue, 10 May")
        XCTAssertEqual(due("2026-05-26T00:00:00Z", done: true), "Due yesterday")
    }

    func testAnEndTheSameDayIsPartOfTheDueText() {
        XCTAssertEqual(due("2026-05-28T08:00:00Z", end: "2026-05-28T09:00:00Z"), "Due tomorrow, 09:00 to 10:00")
        XCTAssertEqual(due("2026-05-28T08:00:00Z", end: "2026-05-29T09:00:00Z"), "Due tomorrow, 09:00")
        XCTAssertEqual(due("2026-05-28T08:00:00Z", end: "2026-05-28T07:00:00Z"), "Due tomorrow, 09:00")
    }

    func testStart() {
        XCTAssertEqual(start("2026-05-29T00:00:00Z"), "Starts Friday")
        XCTAssertEqual(start("2026-05-28T08:00:00Z"), "Starts tomorrow, 09:00")
        XCTAssertEqual(start("2026-05-27T07:00:00Z"), "Starts today, 08:00")
        XCTAssertEqual(start("2026-05-26T00:00:00Z"), "Started")
    }

    func testStartIsHiddenOnTheDueDay() {
        // The case that started this: an all-day start and a timed due date, both tomorrow.
        XCTAssertFalse(TaskDateText.showsStart("2026-05-28T00:00:00Z", due: "2026-05-28T08:00:00Z", calendar: calendar))
        XCTAssertTrue(TaskDateText.showsStart("2026-05-27T00:00:00Z", due: "2026-05-28T08:00:00Z", calendar: calendar))
        XCTAssertTrue(TaskDateText.showsStart("2026-05-28T00:00:00Z", due: nil, calendar: calendar))
        XCTAssertFalse(TaskDateText.showsStart("", due: nil, calendar: calendar))
        XCTAssertFalse(TaskDateText.showsStart(nil, due: nil, calendar: calendar))
    }

    func testSummary() {
        XCTAssertEqual(summary(), "None")
        XCTAssertEqual(summary(due: "", start: "", end: ""), "None")
        XCTAssertEqual(summary(start: "2026-05-29T00:00:00Z"), "Starts Friday")
        XCTAssertEqual(summary(due: "2026-05-29T00:00:00Z", start: "2026-05-28T00:00:00Z"), "Due Friday · Starts tomorrow")
        XCTAssertEqual(summary(start: "2026-05-28T00:00:00Z", end: "2026-05-29T00:00:00Z"), "Starts tomorrow · Ends Friday")
        XCTAssertEqual(
            summary(due: "2026-05-28T08:00:00Z", start: "2026-05-28T08:00:00Z", end: "2026-05-28T09:00:00Z"),
            "Due tomorrow, 09:00 to 10:00"
        )
        XCTAssertEqual(
            summary(due: "2026-05-26T08:00:00Z", end: "2026-05-26T09:00:00Z"), "Overdue, yesterday · Ends yesterday"
        )
    }

    /// The sheet's promise has to match where `SmartViewGrouping` puts the task.
    func testPlacementMatchesTheGrouping() throws {
        let store = try makeStore()
        let project = try seedProject(store)
        let cases = [
            ("2026-05-26T00:00:00Z", "Appears in Today under Overdue."), ("2026-05-27T00:00:00Z", "Appears in Today."),
            ("2026-05-27T18:00:00Z", "Appears in Today under This Evening."),
            ("2026-05-28T08:00:00Z", "Appears in Upcoming under Tomorrow."),
            ("2026-05-29T00:00:00Z", "Appears in Upcoming under Friday.")
        ]
        for (iso, expected) in cases {
            let text = TaskDateText.placement(due: iso, now: now, calendar: calendar, eveningHour: 18)
            XCTAssertEqual(text, expected)
            let item = TaskListItem(
                task: try store.createTask(TaskInput(title: "Task", projectLocalId: project, dueDate: iso)), labels: [], projectTitle: nil
            )
            let today = SmartViewGrouping.today([item], now: now, calendar: calendar).first { !$0.items.isEmpty }
            let group = today ?? SmartViewGrouping.upcoming([item], now: now, calendar: calendar).first
            XCTAssertTrue(expected.contains(try XCTUnwrap(group).label), "\(iso) is under \(group?.label ?? "nothing")")
        }
        XCTAssertEqual(
            TaskDateText.placement(due: nil, now: now, calendar: calendar), "Without a due date, it won't appear in Today or Upcoming."
        )
    }
}

final class TaskDatesDraftTests: XCTestCase {
    private var calendar: Calendar { .cria }

    private func day(_ number: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: number)) ?? Date()
    }

    func testRoundTripsDaysAndTimes() {
        let timed = DueDates.timedISO(calendar.date(bySettingHour: 9, minute: 30, second: 0, of: day(10)) ?? Date())
        let draft = TaskDatesDraft(due: timed, start: "2026-06-08T00:00:00Z")
        XCTAssertEqual(draft.due.iso(), timed)
        XCTAssertEqual(draft.start.iso(), "2026-06-08T00:00:00Z")
        XCTAssertEqual(TaskDatesDraft(due: nil).due.iso(), "", "no day clears the date")
    }

    func testAChangedDayKeepsItsTime() {
        let timed = DueDates.timedISO(calendar.date(bySettingHour: 9, minute: 30, second: 0, of: day(10)) ?? Date())
        var draft = TaskDatesDraft(due: timed)
        draft.setDay(day(12), for: .due)
        XCTAssertEqual(draft.due.iso(), DueDates.timedISO(calendar.date(bySettingHour: 9, minute: 30, second: 0, of: day(12)) ?? Date()))
    }

    func testAStartCannotPassTheDueDay() {
        var draft = TaskDatesDraft(due: "2026-06-10T00:00:00Z")
        draft.setDay(day(11), for: .start)
        XCTAssertNil(draft.start.day)
        draft.setDay(day(10), for: .start)
        XCTAssertEqual(draft.start.iso(), "2026-06-10T00:00:00Z")
    }

    func testMovingTheDueDateClearsOnlyALaterStart() {
        var draft = TaskDatesDraft(due: "2026-06-10T00:00:00Z", start: "2026-06-08T00:00:00Z")
        draft.setDay(day(9), for: .due)
        XCTAssertEqual(draft.start.iso(), "2026-06-08T00:00:00Z")
        draft.setDay(day(7), for: .due)
        XCTAssertEqual(draft.start.iso(), "")
        XCTAssertEqual(draft.due.iso(), "2026-06-07T00:00:00Z")
    }

    func testAnyStartIsAllowedWithoutADueDate() {
        var draft = TaskDatesDraft(due: nil)
        draft.setDay(day(20), for: .start)
        XCTAssertEqual(draft.start.iso(), "2026-06-20T00:00:00Z")
        draft.clear(.start)
        XCTAssertNil(draft.start.day)
    }
}
