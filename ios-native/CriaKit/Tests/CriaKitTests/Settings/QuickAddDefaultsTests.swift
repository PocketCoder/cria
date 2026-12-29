import XCTest
@testable import CriaKit

final class QuickAddDefaultsTests: XCTestCase {
    private func frontend(_ json: String) throws -> JSONBody {
        let value = try decodeFixture(JSONValue.self, json)
        return value.objectValue ?? [:]
    }

    func testReadsVikunjaWebKeys() throws {
        let defaults = QuickAddDefaults(frontend: try frontend(
            #"{"default_due_time": "17:30", "quick_add_default_reminders": [{"relative_period": -3600}, {"relative_period": 0}]}"#
        ))
        XCTAssertEqual(defaults.dueTime, DefaultDueTime(hour: 17, minute: 30))
        XCTAssertEqual(defaults.reminderPeriods, [-3600, 0])
        let now = try XCTUnwrap(DueDates.parse("2026-05-27T10:00:00Z"))
        XCTAssertEqual(
            defaults.reminders(forDue: "2026-05-28T17:30:00Z", now: now, calendar: utcCalendar),
            [.beforeDue(seconds: 3600), .beforeDue(seconds: 0)]
        )
    }

    func testMissingOrMalformedValuesReadAsNone() throws {
        XCTAssertEqual(QuickAddDefaults(frontend: [:]), QuickAddDefaults())
        let bad = QuickAddDefaults(frontend: try frontend(
            #"{"default_due_time": "25:99", "quick_add_default_reminders": [{"relative_period": "x"}, {}, 5]}"#
        ))
        XCTAssertNil(bad.dueTime)
        XCTAssertEqual(bad.reminderPeriods, [])
        XCTAssertNil(DefaultDueTime(text: ""))
        XCTAssertNil(DefaultDueTime(text: "9:30"))
    }

    func testTimeWritesAsHHmmAndClearsWithEmptyString() {
        XCTAssertEqual(
            QuickAddDefaults.changeDueTime(DefaultDueTime(hour: 9, minute: 5)).frontend,
            ["default_due_time": .string("09:05")]
        )
        XCTAssertEqual(QuickAddDefaults.changeDueTime(nil).frontend, ["default_due_time": .string("")])
    }

    func testRemindersWriteTheWholeListAsRelativePeriods() {
        let change = QuickAddDefaults.changeReminders([-3600, 0])
        XCTAssertEqual(change.frontend, [
            "quick_add_default_reminders": .array([
                .object(["relative_period": .number(-3600)]), .object(["relative_period": .number(0)])
            ])
        ])
        // An emptied list is kept in the merge-patch (only nulls are dropped), so it clears the server's.
        let patch = FrontendSettings.mergePatch(QuickAddDefaults.changeReminders([]))
        XCTAssertEqual(patch["frontend_settings"]?["quick_add_default_reminders"], .array([]))
    }

    func testMergePatchNamesOnlyTheChangedKey() {
        let patch = FrontendSettings.mergePatch(QuickAddDefaults.changeDueTime(DefaultDueTime(hour: 8, minute: 0)))
        XCTAssertEqual(patch, ["frontend_settings": .object(["default_due_time": .string("08:00")])])
    }

    func testDefaultTimeGoesOnAnAllDayDateOnly() {
        let time = DefaultDueTime(hour: 14, minute: 30)
        XCTAssertEqual(time?.applying(to: "2026-05-28T00:00:00Z", calendar: utcCalendar), "2026-05-28T14:30:00Z")
        XCTAssertEqual(time?.applying(to: "2026-05-28T09:00:00Z", calendar: utcCalendar), "2026-05-28T09:00:00Z")
    }

    func testTodayStaysAllDayOnceTheDefaultTimeHasPassed() throws {
        let time = try XCTUnwrap(DefaultDueTime(hour: 9, minute: 0))
        let morning = try XCTUnwrap(DueDates.parse("2026-05-27T08:59:00Z"))
        let onTheDot = try XCTUnwrap(DueDates.parse("2026-05-27T09:00:00Z"))
        let afternoon = try XCTUnwrap(DueDates.parse("2026-05-27T15:00:00Z"))
        let today = "2026-05-27T00:00:00Z", tomorrow = "2026-05-28T00:00:00Z"
        func due(_ iso: String, _ now: Date) -> String { time.applyingToDeadline(iso, now: now, calendar: utcCalendar) }
        XCTAssertEqual(due(today, morning), "2026-05-27T09:00:00Z")
        XCTAssertEqual(due(today, onTheDot), today)
        XCTAssertEqual(due(today, afternoon), today)
        XCTAssertEqual(due(tomorrow, afternoon), "2026-05-28T09:00:00Z")
        // A time already on the date is kept, passed or not.
        XCTAssertEqual(due("2026-05-27T11:00:00Z", afternoon), "2026-05-27T11:00:00Z")

        let options = QuickAddOptions(now: afternoon, calendar: utcCalendar, defaultDueTime: time)
        XCTAssertFalse(DueDates.hasTimeOfDay(parseQuickAdd("Buy milk today", options: options).dueDate))
        XCTAssertEqual(utcParts(parseQuickAdd("Buy milk tomorrow", options: options).dueDate)?.hour, 9)
        XCTAssertEqual(QuickAddDatePreset.today.iso(now: afternoon, calendar: utcCalendar, defaultDueTime: time), today)
    }

    func testDefaultRemindersAlreadyPastAreLeftOut() throws {
        let defaults = QuickAddDefaults(reminderPeriods: [0, -3600, -86_400])
        let now = try XCTUnwrap(DueDates.parse("2026-05-27T15:00:00Z"))
        func reminders(_ due: String) -> [QuickAddReminder] { defaults.reminders(forDue: due, now: now, calendar: utcCalendar) }
        XCTAssertEqual(reminders(""), [])
        XCTAssertEqual(reminders("2026-05-27T00:00:00Z"), [])
        XCTAssertEqual(reminders("2026-05-27T15:30:00Z"), [.beforeDue(seconds: 0)])
        XCTAssertEqual(reminders("2026-05-28T09:00:00Z"), [.beforeDue(seconds: 0), .beforeDue(seconds: 3600)])
        XCTAssertEqual(reminders("2026-05-29T09:00:00Z").count, 3)
    }

    func testParserGivesATypedDateTheDefaultTime() {
        let time = DefaultDueTime(hour: 14, minute: 30)
        let options = QuickAddOptions(now: quickAddNow, calendar: utcCalendar, defaultDueTime: time)
        let day = parseQuickAdd("Buy milk tomorrow", options: options)
        XCTAssertEqual(utcParts(day.dueDate)?.day, 28)
        XCTAssertEqual(utcParts(day.dueDate)?.hour, 14)
        XCTAssertEqual(utcParts(day.dueDate)?.minute, 30)
        let timed = parseQuickAdd("Buy milk tomorrow at 5pm", options: options)
        XCTAssertEqual(utcParts(timed.dueDate)?.hour, 17)
        let plain = parseQuickAdd("Buy milk tomorrow", options: QuickAddOptions(now: quickAddNow, calendar: utcCalendar))
        XCTAssertFalse(DueDates.hasTimeOfDay(plain.dueDate))
    }

    func testLegacyMacReminderMigratesOnlyWhenTheServerHasNoList() throws {
        XCTAssertEqual(QuickAddDefaults.migratedReminders(frontend: [:], legacySecondsBefore: 3600), [-3600])
        XCTAssertEqual(QuickAddDefaults.migratedReminders(frontend: [:], legacySecondsBefore: 0), [0])
        XCTAssertNil(QuickAddDefaults.migratedReminders(frontend: [:], legacySecondsBefore: -1))
        XCTAssertNil(QuickAddDefaults.migratedReminders(frontend: [:], legacySecondsBefore: nil))
        let held = try frontend(#"{"quick_add_default_reminders": []}"#)
        XCTAssertNil(QuickAddDefaults.migratedReminders(frontend: held, legacySecondsBefore: 3600))
    }

    func testTitles() {
        XCTAssertEqual(QuickAddDefaults.title(forPeriod: 0), "At the deadline")
        XCTAssertEqual(QuickAddDefaults.title(forPeriod: -3600), "1 hour before")
        XCTAssertEqual(QuickAddDefaults.title(forPeriod: -172_800), "2 days before")
        XCTAssertEqual(QuickAddDefaults.title(forPeriod: -604_800), "1 week before")
        XCTAssertEqual(QuickAddDefaults.title(forPeriod: 1_800), "30 minutes after")
        XCTAssertEqual(QuickAddDefaults.options(including: [-7_200]).first, 0)
        XCTAssertTrue(QuickAddDefaults.options(including: [-7_200]).contains(-7_200))
    }

    func testGeneralSettingsCarriesTheDefaultsAndUndoesThem() throws {
        let value = try decodeFixture(
            JSONValue.self, #"{"settings": {"frontend_settings": {"default_due_time": "10:00"}}}"#
        )
        let previous = GeneralSettings(user: value)
        XCTAssertEqual(previous.quickAddDefaults.dueTime, DefaultDueTime(hour: 10, minute: 0))
        var applied = previous
        applied.quickAddDefaults.dueTime = nil
        XCTAssertEqual(applied.undoing(applied: applied, previous: previous).quickAddDefaults, previous.quickAddDefaults)
    }
}
