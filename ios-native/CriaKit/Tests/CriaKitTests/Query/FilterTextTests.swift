import XCTest
@testable import CriaKit

final class FilterTextTests: XCTestCase {
    private let names = FilterText.Names(labels: ["urgent": 3, "home": 5, "Deep work": 9], projects: ["Work": 4])

    func testForApiRenamesFieldsAndMapsTitlesToIds() {
        XCTAssertEqual(FilterText.forApi("dueDate < now && done = false", names: names), "due_date < now && done = false")
        XCTAssertEqual(FilterText.forApi("labels in urgent, home", names: names), "labels in 3, 5")
        XCTAssertEqual(FilterText.forApi("labels in 'urgent, Home'", names: names), "labels in 3, 5")
        XCTAssertEqual(FilterText.forApi("project = Work || createdBy = bob", names: names), "project = 4 || created_by = bob")
        XCTAssertEqual(FilterText.forApi("labels = 'Deep work'", names: names), "labels = 9")
    }

    func testForApiLeavesUnknownTitlesAndOtherFieldsAlone() {
        XCTAssertEqual(FilterText.forApi("labels = mystery", names: names), "labels = mystery")
        XCTAssertEqual(FilterText.forApi("title like home", names: names), "title like home")
        XCTAssertEqual(FilterText.forApi("labels in 3, 5", names: names), "labels in 3, 5")
    }

    func testFromApiRestoresTheTypedForm() {
        XCTAssertEqual(FilterText.fromApi("due_date < now/d && labels in 3, 9", names: names),
                       "dueDate < now/d && labels in urgent, 'Deep work'")
        XCTAssertEqual(FilterText.fromApi("project_id = 4 && labels = 77", names: names), "project = Work && labels = 77")
        XCTAssertEqual(FilterText.fromApi("created_by = bob", names: names), "created_by = bob")
    }

    func testRoundTripCompilesTheSame() throws {
        let typed = "dueDate > now && labels in urgent, home && project = Work"
        let api = FilterText.forApi(typed, names: names)
        XCTAssertEqual(FilterText.fromApi(api, names: names), typed)
        XCTAssertNoThrow(try compileFilter(try parseFilterQuery(api).ast, includeNulls: false))
    }
}
