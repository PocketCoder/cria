import XCTest
@testable import CriaKit

/// Server replies that vary in shape, and fields that must be sent back.
final class WireFormatTests: XCTestCase {
    func testViewFilterObjectDecodesAsJSONText() throws {
        let view = try decodeFixture(ViewResponse.self, """
            {"id": 3, "title": "List", "project_id": 1, "view_kind": "list",
             "filter": {"filter": "done = false", "filter_include_nulls": false}}
            """)
        let text = try XCTUnwrap(view.filter)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        XCTAssertEqual(object["filter"] as? String, "done = false")
    }

    func testViewFilterStringAndNullDecode() throws {
        let base = #""id": 3, "title": "L", "project_id": 1, "view_kind": "list""#
        let plain = try decodeFixture(ViewResponse.self, "{\(base), \"filter\": \"done = false\"}")
        XCTAssertEqual(plain.filter, "done = false")
        let none = try decodeFixture(ViewResponse.self, "{\(base), \"filter\": null}")
        XCTAssertNil(none.filter)
    }

    func testProjectIdentifierIsStoredAndSentBack() throws {
        let store = try makeStore()
        let json = #"{"id": 1, "title": "Work", "identifier": "WRK"}"#
        let localId = try XCTUnwrap(store.upsertProjectFromServer(try decodeFixture(ProjectResponse.self, json), rawJSON: json))
        let record = try XCTUnwrap(try store.projects().first { $0.localId == localId })
        XCTAssertEqual(record.identifier, "WRK")
        let body = try ProjectExecutor().body(record, store: store)
        XCTAssertEqual(body["identifier"], .string("WRK"))
    }

    func testOneBadNestedItemDoesNotDropTheTask() throws {
        let task = try decodeFixture(TaskResponse.self, """
        {"id": 1, "project_id": 1, "title": "x", "labels": [{"id": 1, "title": "ok"}, {"title": 5}, "junk"],
         "related_tasks": {"subtask": [{"id": 2}, {"title": "no id"}]}}
        """)
        XCTAssertEqual(task.labels?.count, 1)
        XCTAssertEqual(task.relatedTasks?["subtask"]?.count, 1)
    }

    func testCaldavTokensDecode() async throws {
        let transport = StubTransport { _, _ in (200, #"[{"id": 4, "created": "2026-01-01T00:00:00Z"}]"#, [:]) }
        let api = ApiClient(session: FakeSession(), core: HTTPCore(transport: transport))
        let tokens = try await api.caldavTokens()
        XCTAssertEqual(tokens.map(\.id), [4])
        XCTAssertNil(tokens.first?.token)
    }
}
