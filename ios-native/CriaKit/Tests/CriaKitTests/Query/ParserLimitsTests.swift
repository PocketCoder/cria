import XCTest
@testable import CriaKit

/// Typed numbers and dates out of range, and weekday words read alike by search and quick add.
final class ParserLimitsTests: XCTestCase {
    func testSearchNextWeekdayMatchesQuickAdd() {
        // Monday 2026-05-25: "next friday" is 5 June in both parsers (chrono-node's reading).
        XCTAssertEqual(nextWeekdayOffset(6, from: 2), 11)
        // Sunday: next Friday is 5 days on, next Sunday 7.
        XCTAssertEqual(nextWeekdayOffset(6, from: 1), 5)
        XCTAssertEqual(nextWeekdayOffset(1, from: 1), 7)
    }

    func testHugeRecurrenceNumbersDoNotTrap() {
        XCTAssertNil(parseQuickAdd("Water plants every 999999999999999 days").repeatAfter)
        XCTAssertNil(parseQuickAdd("Water plants every 9223372036854775807 weeks").repeatAfter)
        XCTAssertEqual(parseQuickAdd("Water plants every 2 days").repeatAfter, 172_800)
    }

    func testHugeFilterOffsetsDoNotTrap() throws {
        XCTAssertNoThrow(try parseFilterQuery("dueDate < now+2000000000000000000w"))
        XCTAssertNoThrow(try parseFilterQuery("dueDate < now+99999999999999999999d"))
    }

    func testImpossibleDatesDoNotRollOver() {
        XCTAssertNil(parseQuickAdd("Pay 2026-13-01").dueDate)
        XCTAssertNil(parseQuickAdd("Pay 2026-02-30").dueDate)
        XCTAssertNotNil(parseQuickAdd("Pay 2026-02-28").dueDate)
    }
}
