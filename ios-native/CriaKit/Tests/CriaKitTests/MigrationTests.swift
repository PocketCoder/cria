import GRDB
import XCTest
@testable import CriaKit

final class MigrationTests: XCTestCase {
    func testBundleContainsTwentyTwoMigrationsInOrder() throws {
        let sources = try CriaMigrations.sources()
        XCTAssertEqual(sources.count, 22)
        XCTAssertEqual(sources.first?.id, "001_initial")
        XCTAssertEqual(sources.last?.id, "022_account_owner")
    }

    func testFreshDatabaseReachesVersionTwentyTwo() throws {
        let queue = try DatabaseQueue()
        try CriaMigrations.migrate(queue)
        let applied = try queue.read { database in
            try CriaMigrations.migrator().appliedMigrations(database)
        }
        XCTAssertEqual(applied.count, 22)
        XCTAssertEqual(applied.last, "022_account_owner")
    }

    /// 020: the search index follows title and description edits only.
    func testSearchTriggerFiresOnlyOnTitleOrDescription() throws {
        let queue = try DatabaseQueue()
        try CriaMigrations.migrate(queue)
        let sql = try queue.read { database in
            try String.fetchOne(database, sql: "SELECT sql FROM sqlite_master WHERE type = 'trigger' AND name = 'tasks_fts_au'")
        }
        XCTAssertTrue(sql?.contains("AFTER UPDATE OF title, description ON tasks") ?? false)
    }

    func testFTSTableExistsAfterMigration() throws {
        let queue = try DatabaseQueue()
        try CriaMigrations.migrate(queue)
        let exists = try queue.read { database in
            try Bool.fetchOne(
                database,
                sql: "SELECT EXISTS(SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'tasks_fts')"
            )
        }
        XCTAssertEqual(exists, true)
    }

    func testMigrateIsIdempotent() throws {
        let queue = try DatabaseQueue()
        try CriaMigrations.migrate(queue)
        XCTAssertNoThrow(try CriaMigrations.migrate(queue))
    }
}
