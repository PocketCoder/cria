@testable import CriaKit
import XCTest

final class GanttRowsTests: XCTestCase {
    private func node(_ id: String, indent: Int = 0) -> GanttNode {
        GanttNode(taskLocalId: id, title: id, indentLevel: indent)
    }

    func testSectionsGroupRootsAndCarrySubtasks() {
        let nodes = [node("a"), node("a1", indent: 1), node("b"), node("c"), node("loose")]
        let result = GanttRows.sectioned(nodes, sectionOf: ["a": 1, "b": 0, "c": 1], titles: ["To do", "Doing", "Done"])
        XCTAssertEqual(result.nodes.map(\.taskLocalId), ["loose", "b", "a", "a1", "c"])
        XCTAssertEqual(result.rows.headings, [
            GanttHeading(title: "To do", count: 1, row: 1), GanttHeading(title: "Doing", count: 2, row: 3)
        ])
        XCTAssertEqual((0..<5).map { result.rows.row(of: $0) }, [0, 2, 4, 5, 6])
        XCTAssertEqual(result.rows.total, 7)
    }

    func testDraggedRowsSkipHeadings() {
        let result = GanttRows.sectioned([node("a"), node("b"), node("c")], sectionOf: ["a": 0, "b": 0, "c": 1], titles: ["One", "Two"])
        // Rows: One, a, b, Two, c.
        XCTAssertEqual(result.rows.nodeOffset(from: 0, rowOffset: 1), 1)
        XCTAssertEqual(result.rows.nodeOffset(from: 0, rowOffset: 2), 1)
        XCTAssertEqual(result.rows.nodeOffset(from: 0, rowOffset: 3), 2)
        XCTAssertEqual(result.rows.nodeOffset(from: 2, rowOffset: -2), -1)
        XCTAssertEqual(result.rows.nodeOffset(from: 0, rowOffset: -5), 0)
    }

    func testPlainRowsHaveNoHeadings() {
        let rows = GanttRows(count: 3)
        XCTAssertEqual(rows.total, 3)
        XCTAssertEqual(rows.row(of: 2), 2)
        XCTAssertEqual(rows.nodeOffset(from: 0, rowOffset: 2), 2)
    }

    func testShiftedDeadlineKeepsItsKind() throws {
        XCTAssertEqual(DueDates.shifted("2026-12-30T00:00:00Z", days: 3), "2027-01-02T00:00:00Z")
        let timed = try XCTUnwrap(DueDates.shifted("2026-12-30T15:30:00Z", days: -1))
        XCTAssertEqual(DueDates.parse(timed), DueDates.parse("2026-12-29T15:30:00Z"))
        XCTAssertNil(DueDates.shifted("not a date", days: 1))
    }

    func testMonthsFitMoreThanWeeksAndWeeksMoreThanDays() {
        let widths = GanttZoom.allCases.map { $0.dayWidth(wideDays: false) }
        XCTAssertEqual(widths, widths.sorted(by: >))
        // At least 1,800 points at every zoom.
        XCTAssertTrue(GanttZoom.allCases.allSatisfy { Double($0.minimumDays) * $0.dayWidth(wideDays: false) >= 1_800 })
        XCTAssertFalse(GanttZoom.days.isWeekly)
        XCTAssertTrue(GanttZoom.months.isWeekly)
    }
}
