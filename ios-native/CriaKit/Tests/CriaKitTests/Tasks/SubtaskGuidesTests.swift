import XCTest
@testable import CriaKit

final class SubtaskGuidesTests: XCTestCase {
    func testAParentAndItsSubtasksShareOneLineThatEndsAtTheLast() {
        XCTAssertEqual(SubtaskGuides.lines(depths: [0, 1, 1, 0]), [
            SubtaskGuides(startsBelow: true), SubtaskGuides(through: [0]), SubtaskGuides(endsAtRow: true), SubtaskGuides()
        ])
    }

    func testTheOuterLineRunsPastANestedGroup() {
        XCTAssertEqual(SubtaskGuides.lines(depths: [0, 1, 2, 1]), [
            SubtaskGuides(startsBelow: true), SubtaskGuides(through: [0], startsBelow: true),
            SubtaskGuides(through: [0], endsAtRow: true), SubtaskGuides(endsAtRow: true)
        ])
    }

    func testTheOuterLineStopsAtALastSubtaskThatHasItsOwn() {
        XCTAssertEqual(SubtaskGuides.lines(depths: [0, 1, 2, 0, 1]), [
            SubtaskGuides(startsBelow: true), SubtaskGuides(endsAtRow: true, startsBelow: true),
            SubtaskGuides(endsAtRow: true), SubtaskGuides(startsBelow: true), SubtaskGuides(endsAtRow: true)
        ])
    }

    func testPlainRowsHaveNoLines() {
        XCTAssertEqual(SubtaskGuides.lines(depths: [0, 0]), [SubtaskGuides(), SubtaskGuides()])
        XCTAssertEqual(SubtaskGuides.lines(depths: []), [])
    }
}
