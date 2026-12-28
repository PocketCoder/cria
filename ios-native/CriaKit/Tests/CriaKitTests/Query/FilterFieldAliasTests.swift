import GRDB
import XCTest
@testable import CriaKit

/// Vikunja saves filters in snake_case with label ids (its web client converts them for display); Cria must run
/// those as well as its own camelCase, title-based queries.
final class FilterFieldAliasTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_783_598_400)

    private func compile(_ query: String) throws -> CompiledFilter {
        try compileFilter(try parseFilterQuery(query, now: now).ast, includeNulls: false)
    }

    private func store() throws -> CriaStore {
        let store = try makeStore()
        let project = try seedProject(store, serverId: 4, title: "Work")
        try store.database.writer.write { connection in
            let rows: [[DatabaseValueConvertible]] = [
                ["t1", 101, "Write report", "WORK-7", "#E11D48"],
                ["t2", 102, "Call plumber", "WORK-12", "16a34a"]
            ]
            for row in rows {
                try connection.execute(
                    sql: """
                        INSERT INTO tasks (local_id, server_id, project_local_id, title, identifier, hex_color,
                                           updated_at, dirty, deleted)
                        VALUES (?, ?, ?, ?, ?, ?, ?, 0, 0)
                        """,
                    arguments: StatementArguments([row[0], row[1], project, row[2], row[3], row[4], isoNow()])
                )
            }
            try connection.execute(sql: """
                INSERT INTO labels (local_id, server_id, title, updated_at, dirty, deleted)
                VALUES ('l1', 3, 'urgent', '2026-01-01T00:00:00Z', 0, 0), ('l2', 5, 'home', '2026-01-01T00:00:00Z', 0, 0)
                """)
            try connection.execute(sql: """
                INSERT INTO task_labels (task_local_id, label_local_id, updated_at, dirty, deleted)
                VALUES ('t1', 'l1', '2026-01-01T00:00:00Z', 0, 0), ('t2', 'l2', '2026-01-01T00:00:00Z', 0, 1)
                """)
        }
        return store
    }

    private func run(_ store: CriaStore, _ query: String) throws -> [String] {
        let compiled = try compile(query)
        return try store.database.writer.read { connection in
            try String.fetchAll(
                connection,
                sql: "SELECT title FROM tasks t WHERE t.deleted = 0 AND \(compiled.whereClause) ORDER BY title",
                arguments: compiled.arguments
            )
        }
    }

    func testSnakeCaseNamesCompileLikeCamelCase() throws {
        for (snake, camel) in [("due_date", "dueDate"), ("start_date", "startDate"), ("done_at", "doneAt"),
                               ("percent_done", "percentDone")] {
            XCTAssertEqual(try compile("\(snake) > 0").whereClause, try compile("\(camel) > 0").whereClause)
        }
        XCTAssertEqual(try compile("project_id = 4").whereClause, try compile("project = 4").whereClause)
        XCTAssertEqual(try compile("createdBy = bob").whereClause, try compile("created_by = bob").whereClause)
    }

    func testLabelsMatchServerIdsAndTitlesAndSkipRemovedLinks() throws {
        let store = try store()
        XCTAssertEqual(try run(store, "labels in 3, 5"), ["Write report"])
        XCTAssertEqual(try run(store, "labels = urgent"), ["Write report"])
        XCTAssertEqual(try run(store, "labels not in 3"), ["Call plumber"])
        XCTAssertEqual(try run(store, "labels = 5"), [], "a removed label link does not match")
    }

    func testApiOnlyFields() throws {
        let store = try store()
        XCTAssertEqual(try run(store, "id = 102"), ["Call plumber"])
        XCTAssertEqual(try run(store, "index = 7"), ["Write report"])
        XCTAssertEqual(try run(store, "index > 10"), ["Call plumber"])
        XCTAssertEqual(try run(store, "title like report"), ["Write report"])
        XCTAssertEqual(try run(store, "hex_color = e11d48"), ["Write report"])
        XCTAssertEqual(try run(store, "hex_color in '#16A34A'"), ["Call plumber"])
    }

    func testBucketIdCompilesAgainstTaskBuckets() throws {
        let compiled = try compile("bucket_id in 8, 9")
        XCTAssertTrue(compiled.whereClause.hasPrefix("EXISTS (SELECT 1 FROM task_buckets tb"))
        XCTAssertEqual(compiled.params, [.integer(8), .integer(9)])
    }
}
