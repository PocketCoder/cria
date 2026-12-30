import XCTest
@testable import CriaKit

/// Calendars, offsets and times next to midnight.
final class DateEdgeCaseTests: XCTestCase {
    func testGregorianMathsOnABuddhistDevice() throws {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(identifier: "Asia/Bangkok")!
        let now = try XCTUnwrap(DueDates.parse("2026-10-11T03:00:00Z"))
        // Writing through a Buddhist calendar must still give the Gregorian day.
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = buddhist.timeZone
        XCTAssertEqual(DueDates.allDayISO(for: now, calendar: gregorian), "2026-10-11T00:00:00Z")
        XCTAssertEqual(Calendar.cria.identifier, .gregorian)
    }

    func testUpcomingRemindersCompareInstantsNotText() throws {
        let store = try makeStore()
        try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 5)
        // 09:30Z written with a -04:00 offset, and a past reminder written with +02:00.
        let insert = "INSERT INTO task_reminders (task_local_id, reminder_at, notified) VALUES (?, ?, 0)"
        try runSQL(store, insert, [task, "2026-10-11T05:30:00-04:00"])
        try runSQL(store, insert, [task, "2026-10-11T10:30:00+02:00"])
        let now = try XCTUnwrap(DueDates.parse("2026-10-11T09:00:00Z"))
        let upcoming = try store.upcomingReminders(after: now, limit: 60)
        XCTAssertEqual(upcoming.map(\.reminderAt), ["2026-10-11T05:30:00-04:00"])
    }

    func testTimedValueJustAfterMidnightStaysTimed() throws {
        let midnight = try XCTUnwrap(DueDates.parse("2026-05-28T00:00:00Z"))
        let written = DueDates.timedISO(midnight.addingTimeInterval(0.4))
        XCTAssertTrue(DueDates.hasTimeOfDay(written), written)
    }
}
