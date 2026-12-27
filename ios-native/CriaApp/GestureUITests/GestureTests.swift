import XCTest

final class GestureTests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() { continueAfterFailure = true }

    private func launch(_ screen: String) {
        app = XCUIApplication()
        app.launchArguments = ["-gestureDemo", screen]
        app.launch()
        sleep(3)
    }
    private func shot(_ name: String) {
        let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); item.name = name; item.lifetime = .keepAlways; add(item)
    }
    private func item(_ start: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
    }
    private func point(_ element: XCUIElement) -> XCUICoordinate { element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)) }

    func testBoardMenuAndSubtask() {
        launch("board"); shot("board")
        item("Alpha").press(forDuration: 1.2); sleep(1); shot("board-menu")
        let add = app.buttons["Add subtask…"]
        XCTAssertTrue(add.exists, "menu")
        guard add.exists else { return }
        add.tap(); sleep(1); shot("board-subtask-prompt")
        app.typeText("Icing"); app.buttons["Add"].tap(); sleep(2); shot("board-subtask-added")
        XCTAssertTrue(item("0 of 1 subtasks").exists, "subtask in card")
    }
    func testBoardDragToTab() {
        launch("board")
        XCTAssertTrue(item("Doing, 2 tasks").exists)
        point(item("Alpha")).press(forDuration: 0.8, thenDragTo: point(item("Doing, 2 tasks")), withVelocity: 250, thenHoldForDuration: 0.2)
        sleep(2); shot("board-after-tab")
        XCTAssertTrue(item("Doing, 3 tasks").exists, "moved by tab")
    }
    func testBoardQuickDragToTab() {
        launch("board")
        point(item("Alpha")).press(forDuration: 0.45, thenDragTo: point(item("Doing, 2 tasks")), withVelocity: 400, thenHoldForDuration: 0.2)
        sleep(2); shot("board-after-quick-tab")
        XCTAssertTrue(item("Doing, 3 tasks").exists, "moved by tab, short hold")
    }
    func testBoardDragToEdgeTurns() {
        launch("board")
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5))
        point(item("Alpha")).press(forDuration: 0.8, thenDragTo: edge, withVelocity: 250, thenHoldForDuration: 1.9)
        sleep(1); shot("board-after-edge")
        XCTAssertFalse(app.buttons["Duplicate"].exists, "menu closed")
        XCTAssertFalse(item("To do, 3 tasks").isSelected, "board turned")
        XCTAssertTrue(item("To do, 3 tasks").exists)
    }
    func testBoardReorder() {
        launch("board")
        point(item("Charlie")).press(forDuration: 0.8, thenDragTo: point(item("Alpha")), withVelocity: 200, thenHoldForDuration: 0.6)
        sleep(2); shot("board-after-reorder")
        XCTAssertLessThan(item("Charlie").frame.minY, item("Alpha").frame.minY)
    }
    func testBoardDragToNeighbour() {
        launch("board")
        let peek = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.7))
        point(item("Alpha")).press(forDuration: 0.8, thenDragTo: peek, withVelocity: 300, thenHoldForDuration: 0.2)
        sleep(2); shot("board-after-neighbour")
        XCTAssertTrue(item("Doing, 3 tasks").exists, "moved to the peeking column")
    }
    func testGanttDragAndHold() {
        launch("gantt"); shot("gantt")
        let bar = item("Alpha, "); XCTAssertTrue(bar.exists)
        let before = bar.label
        let from = point(bar)
        from.press(forDuration: 0.4, thenDragTo: from.withOffset(CGVector(dx: 90, dy: 0)), withVelocity: 200, thenHoldForDuration: 0.2)
        sleep(2); shot("gantt-dragged")
        XCTAssertNotEqual(item("Alpha, ").label, before, "bar moved")
        item("Bravo, ").press(forDuration: 1.1); sleep(1); shot("gantt-hold")
        XCTAssertTrue(app.buttons["Add subtask…"].exists, "hold menu")
        app.buttons["Add subtask…"].tap(); sleep(2); shot("gantt-subtask-prompt")
        XCTAssertTrue(app.alerts["Add subtask"].exists)
    }
    func testGanttMilestoneAndZoom() {
        launch("gantt")
        let mark = item("Foxtrot, "); let before = mark.label; let from = point(mark)
        from.press(forDuration: 0.4, thenDragTo: from.withOffset(CGVector(dx: -90, dy: 0)), withVelocity: 200, thenHoldForDuration: 0.2)
        sleep(2); shot("gantt-milestone")
        XCTAssertNotEqual(item("Foxtrot, ").label, before, "diamond moved")
        app.buttons["Months"].tap(); sleep(1); shot("gantt-months")
        app.buttons["Weeks"].tap(); sleep(1); shot("gantt-weeks")
        app.buttons["Days"].tap(); sleep(1); app.swipeLeft(); app.swipeLeft(); sleep(1); shot("gantt-scrolled")
        app.buttons["Today"].tap(); sleep(1); shot("gantt-today")
        XCTAssertTrue(item("Alpha, ").isHittable)
    }
}
