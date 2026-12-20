import XCTest
@testable import CriaKit

final class KanbanLanesTests: XCTestCase {
    private var store: CriaStore!
    private var project = ""

    override func setUpWithError() throws {
        store = try makeStore()
        project = try seedProject(store)
    }

    private func task(_ title: String) throws -> TaskRecord {
        try store.createTask(TaskInput(title: title, projectLocalId: project))
    }

    private func column(_ name: String, _ tasks: [TaskRecord]) -> KanbanColumn {
        let bucket = BucketRecord(
            localId: name, serverId: nil, viewLocalId: "v", title: name, position: 0, limit: 0, createdByServerId: nil, updatedAt: ""
        )
        return KanbanColumn(bucket: bucket, tasks: tasks, positions: [:])
    }

    private func titles(_ tasks: [TaskRecord]) -> [String] { tasks.map(\.title) }

    func testEachFamilyIsALaneAndLooseTasksComeLast() throws {
        let suit = try task("Suit"), jacket = try task("Jacket"), shoes = try task("Shoes")
        let food = try task("Food"), tasting = try task("Tasting"), menu = try task("Menu")
        let lanes = KanbanLanes.plan(
            columns: [column("todo", [jacket, shoes, food, tasting]), column("doing", [suit, menu])],
            children: [suit.localId: [jacket.localId], food.localId: [tasting.localId], tasting.localId: [menu.localId]]
        )
        XCTAssertEqual(lanes.map { $0.parent?.title }, ["Food", "Suit", nil])
        // A sub-subtask joins its top-most ancestor's lane, and a mid-level parent stays a card there.
        XCTAssertEqual(titles(lanes[0].cell("todo")), ["Tasting"])
        XCTAssertEqual(titles(lanes[0].cell("doing")), ["Menu"])
        XCTAssertEqual(lanes[1].parentColumn, "doing")
        XCTAssertEqual(titles(lanes[1].cell("todo")), ["Jacket"])
        XCTAssertEqual(titles(lanes[2].cell("todo")), ["Shoes"])
        XCTAssertTrue(lanes[2].cell("doing").isEmpty)
    }

    func testAParentWhoseSubtasksAreOffTheBoardIsAnOrdinaryTask() throws {
        let parent = try task("Parent"), elsewhere = try task("Elsewhere")
        let lanes = KanbanLanes.plan(columns: [column("todo", [parent])], children: [parent.localId: [elsewhere.localId]])
        XCTAssertEqual(lanes.count, 1)
        XCTAssertNil(lanes[0].parent)
        XCTAssertEqual(titles(lanes[0].cell("todo")), ["Parent"])
    }

    func testTheFilterHidesCardsAndEmptyLanesWhoseParentItHides() throws {
        let suit = try task("Suit"), jacket = try task("Jacket"), shoes = try task("Shoes")
        let lanes = KanbanLanes.plan(
            columns: [column("todo", [suit, jacket, shoes])], children: [suit.localId: [jacket.localId]],
            shows: { $0.title == "Shoes" }
        )
        XCTAssertEqual(lanes.map { $0.parent?.title }, [nil])
        XCTAssertEqual(titles(lanes[0].cell("todo")), ["Shoes"])
    }

    func testAParentCycleStillEndsUpInOneLane() throws {
        let one = try task("One"), two = try task("Two")
        let lanes = KanbanLanes.plan(
            columns: [column("todo", [one, two])], children: [one.localId: [two.localId], two.localId: [one.localId]]
        )
        XCTAssertEqual(lanes.flatMap { titles($0.cell("todo")) }.count + lanes.compactMap(\.parent).count, 2)
    }
}
