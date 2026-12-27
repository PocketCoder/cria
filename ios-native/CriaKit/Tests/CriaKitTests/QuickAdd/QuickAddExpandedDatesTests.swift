import XCTest
@testable import CriaKit

/// The expanded syntax's Todoist-style date and repeat words (`QuickAddExpandedDates.swift`). "Now" is Thursday
/// 24 June 2021, 12:00 UTC.
final class QuickAddExpandedDatesTests: XCTestCase {
    private func expanded(_ text: String) -> QuickAddResult {
        parseQuickAdd(text, options: QuickAddOptions(now: june24, mode: .vikunja, calendar: utcCalendar, expanded: true))
    }

    func testShortDayWords() {
        XCTAssertEqual(stamp(expanded("Lorem tod").dueDate), "2021-6-24")
        XCTAssertEqual(stamp(expanded("Lorem tom").dueDate), "2021-6-25")
        XCTAssertEqual(stamp(expanded("Lorem tmrw").dueDate), "2021-6-25")
        XCTAssertEqual(expanded("Lorem tmrw").title, "Lorem")
        XCTAssertEqual(stamp(expanded("Lorem Yesterday").dueDate), "2021-6-23")
        XCTAssertEqual(expanded("Lorem yesterday").title, "Lorem")
    }

    func testShortWordsNeedLowerCaseAndAWholeWord() {
        XCTAssertNil(expanded("Call Tom").dueDate)
        XCTAssertEqual(expanded("Call Tom").title, "Call Tom")
        XCTAssertNil(expanded("Buy tomatoes").dueDate)
        XCTAssertNil(expanded("Toddler group").dueDate)
    }

    func testNextWeekend() {
        let offset = CriaRules.current.weekendOffset(from: utcDate(2021, 6, 24), calendar: utcCalendar) + 7
        let expected = stamp(DueDates.allDayISO(for: utcDate(2021, 6, 24 + offset), calendar: utcCalendar))
        let result = expanded("Hike next weekend")
        XCTAssertEqual(stamp(result.dueDate), expected)
        XCTAssertEqual(result.title, "Hike")
    }

    func testMinutesAndYears() {
        XCTAssertEqual(stamp(expanded("Tea in 30 minutes").dueDate), "2021-6-24 12:30")
        XCTAssertEqual(stamp(expanded("Renew in 2 years").dueDate), "2023-6-24")
        XCTAssertEqual(expanded("Renew in 2 years").title, "Renew")
    }

    func testTimesWithoutAt() {
        XCTAssertEqual(stamp(expanded("Gym 6am").dueDate), "2021-6-24 6:0")
        XCTAssertEqual(stamp(expanded("Gym tomorrow 5:30 pm").dueDate), "2021-6-25 17:30")
        // "Now" is 12:00, which a time alone may not equal (as upstream), so midnight stands in for noon here.
        XCTAssertEqual(stamp(expanded("Bins midnight").dueDate), "2021-6-24 0:0")
        XCTAssertEqual(stamp(expanded("Lunch tomorrow at noon").dueDate), "2021-6-25 12:0")
        XCTAssertEqual(expanded("Gym 6am").title, "Gym")
    }

    func testBareClockTimeStaysText() {
        XCTAssertEqual(expanded("Gym tomorrow 17:30").title, "Gym 17:30")
        XCTAssertEqual(stamp(expanded("Gym tomorrow 17:30").dueDate), "2021-6-25")
    }

    func testPartOfDayAfterADate() {
        let morning = expanded("Run tomorrow morning")
        XCTAssertEqual(stamp(morning.dueDate), "2021-6-25 9:0")
        XCTAssertEqual(morning.title, "Run")
        XCTAssertEqual(stamp(expanded("Call friday in the evening").dueDate), "2021-6-25 18:0")
        // A time written out wins over the part of the day.
        XCTAssertEqual(stamp(expanded("Call tomorrow morning at 8am").dueDate), "2021-6-25 8:0")
    }

    func testPartOfDayAloneIsText() {
        XCTAssertNil(expanded("Morning run").dueDate)
        XCTAssertEqual(expanded("Morning run").title, "Morning run")
    }

    func testNextWeekdayIsTheFollowingWeek() {
        XCTAssertEqual(stamp(expanded("Report next friday").dueDate), "2021-7-2")
        XCTAssertEqual(stamp(expanded("Report friday").dueDate), "2021-6-25")
        // Without the expanded syntax "next" changes nothing, as in Vikunja-web.
        XCTAssertEqual(stamp(magic("Report next friday").dueDate), "2021-6-25")
    }

    func testEveryWeekday() {
        let result = expanded("Bins every monday")
        XCTAssertEqual(result.title, "Bins")
        XCTAssertEqual(result.repeatAfter, 604_800)
        XCTAssertEqual(result.repeatMode, 0)
        XCTAssertEqual(stamp(result.dueDate), "2021-6-28")
    }

    func testEveryOtherWeekday() {
        let result = expanded("Bins every other friday")
        XCTAssertEqual(result.title, "Bins")
        XCTAssertEqual(result.repeatAfter, 1_209_600)
        XCTAssertEqual(stamp(result.dueDate), "2021-6-25")
    }

    func testEveryOtherUnit() {
        XCTAssertEqual(expanded("Water plants every other week").repeatAfter, 1_209_600)
        XCTAssertEqual(expanded("Water plants every other week").title, "Water plants")
        XCTAssertEqual(expanded("Pay rent every other month").repeatAfter, 5_184_000)
        XCTAssertEqual(expanded("Stretch every other day").repeatAfter, 172_800)
    }

    func testDefaultModeIsUnchanged() {
        XCTAssertNil(magic("Gym 6am").dueDate)
        XCTAssertNil(magic("Lorem tom").dueDate)
        XCTAssertNil(magic("Water plants every other week").repeatAfter)
    }
}
