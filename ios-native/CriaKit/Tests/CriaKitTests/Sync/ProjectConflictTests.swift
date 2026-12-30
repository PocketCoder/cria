import XCTest
@testable import CriaKit

/// What counts as a conflict, and settling one on a project.
final class ProjectConflictTests: XCTestCase {
    private func dirtyProject(_ store: CriaStore) throws -> String {
        let json = #"{"id": 1, "title": "Work", "description": "a"}"#
        let localId = try XCTUnwrap(store.upsertProjectFromServer(try decodeFixture(ProjectResponse.self, json), rawJSON: json))
        try runSQL(store, "UPDATE projects SET title = 'Mine', dirty = 1 WHERE local_id = ?", [localId])
        let theirs = #"{"id": 1, "title": "Theirs", "description": "a"}"#
        try store.upsertProjectFromServer(try decodeFixture(ProjectResponse.self, theirs), rawJSON: theirs)
        return localId
    }

    func testSameInstantInAnotherOffsetIsNotAConflict() {
        XCTAssertTrue(conflictValuesEqual(field: "due_date", "2026-10-12T09:00:00+01:00", "2026-10-12T08:00:00Z"))
        XCTAssertTrue(conflictValuesEqual(field: "start_date", "0001-01-01T00:00:00Z", nil))
        XCTAssertFalse(conflictValuesEqual(field: "due_date", "2026-10-12T09:00:00Z", "2026-10-13T09:00:00Z"))
        XCTAssertTrue(conflictValuesEqual(field: "description", nil, ""))
        XCTAssertFalse(conflictValuesEqual(field: "title", "a", "b"))
    }

    func testPullRecordsAProjectConflictAndUseTheirsTakesTheServerTitle() throws {
        let store = try makeStore()
        let localId = try dirtyProject(store)
        let conflict = try XCTUnwrap(try store.unresolvedConflicts().first)
        XCTAssertEqual(conflict.entityType, "project")
        XCTAssertEqual(conflict.fields, ["title"])
        try store.resolveConflictUseTheirs(id: conflict.id)
        XCTAssertEqual(try store.projects().first { $0.localId == localId }?.title, "Theirs")
        XCTAssertTrue(try store.unresolvedConflicts().isEmpty)
    }

    func testKeepMineOnAProjectQueuesItsUpdate() throws {
        let store = try makeStore()
        let localId = try dirtyProject(store)
        let conflict = try XCTUnwrap(try store.unresolvedConflicts().first)
        try store.resolveConflictKeepMine(id: conflict.id)
        let ops = try store.outboxRows()
        XCTAssertEqual(ops.map(\.entityType), ["project"])
        XCTAssertEqual(ops.first?.entityLocalId, localId)
        XCTAssertEqual(try store.projects().first { $0.localId == localId }?.title, "Mine")
    }
}
