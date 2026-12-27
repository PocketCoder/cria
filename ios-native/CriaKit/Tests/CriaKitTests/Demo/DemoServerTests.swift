import Foundation
import XCTest
@testable import CriaKit

/// The marketing screenshots depend on the demo server filling every screen through the real sync.
final class DemoServerTests: XCTestCase {
    private func syncedStore() async throws -> CriaStore {
        let store = try makeStore()
        let api = ApiClient(serverURL: DemoServer.address, token: "demo", core: HTTPCore(transport: DemoServer()))
        let drainer = OutboxDrainer(api: api, store: store)
        let coordinator = SyncCoordinator(puller: Puller(api: api, store: store), drainer: drainer, store: store)
        await coordinator.forceSync()
        XCTAssertEqual(coordinator.status.current.errors, [])
        return store
    }

    func testASyncStoresEveryProjectAndTask() async throws {
        let store = try await syncedStore()
        XCTAssertEqual(try store.projects().count, DemoContent.projects.count)
        XCTAssertEqual(try store.tasks(matching: TaskQuery(includeDone: true)).count, DemoContent.tasks.count)
        XCTAssertEqual(try outboxRows(store).count, 0)
    }

    func testTodayHasDaytimeAndEveningTasks() async throws {
        let store = try await syncedStore()
        XCTAssertEqual(try store.smartGroups(.today).map(\.key), ["today", SmartViewGrouping.eveningKey])
    }

    func testTheBoardHasCardsInEveryColumn() async throws {
        let store = try await syncedStore()
        let project = try XCTUnwrap(try store.resolveProjectId("\(DemoContent.websiteProject)"))
        let board = try XCTUnwrap(try store.views(forProject: project).first { $0.viewKind == .kanban })
        let columns = try store.kanbanColumns(viewLocalId: board.localId)
        XCTAssertEqual(columns.map(\.bucket.title), ["To do", "In progress", "Review", "Done"])
        XCTAssertFalse(columns.contains { $0.tasks.isEmpty })
    }

    func testTheTimelineHasBarsAndDependencies() async throws {
        let store = try await syncedStore()
        let project = try XCTUnwrap(try store.resolveProjectId("\(DemoContent.kitchenProject)"))
        let gantt = try store.ganttData(projectLocalId: project, includeDone: true)
        XCTAssertEqual(gantt.nodes.count, 10)
        XCTAssertEqual(gantt.edges.count, 7)
    }

    func testImagesComeFromTheArtwork() async throws {
        let server = DemoServer { $0 == "cover-9001" ? Data([1]) : nil }
        let api = ApiClient(serverURL: DemoServer.address, token: "demo", core: HTTPCore(transport: server))
        let cover = try await api.send(.get, "/tasks/501/attachments/9001")
        XCTAssertEqual(cover.data, Data([1]))
        let missing = try await api.projectBackground(projectId: 5)
        XCTAssertNil(missing)
    }
}
