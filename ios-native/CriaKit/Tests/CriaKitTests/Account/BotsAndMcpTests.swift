import XCTest
@testable import CriaKit

/// Bot users, MCP connection presets and the token permission names they rely on.
final class BotsAndMcpTests: XCTestCase {
    private let routes = #"""
    {"tasks": {"read_all": {}, "read_one": {}, "create": {}, "update": {}, "delete": {}},
     "labels": {"read_all": {}, "create": {}},
     "mcp": {"access": {}}}
    """#

    func testGroupsUseTheServersPermissionNames() throws {
        let groups = ApiTokenPermissions.groups(fromRoutes: try decodeFixture(JSONValue.self, routes))
        XCTAssertEqual(groups.map(\.group), ["labels", "mcp", "tasks"])
        XCTAssertEqual(groups[1].permissions.map(\.id), ["mcp:access"])
        XCTAssertEqual(groups[1].permissions.map(\.label), ["Access"])
        XCTAssertEqual(groups[2].permissions.map(\.id).first, "tasks:read_all")
        XCTAssertEqual(groups[2].permissions.map(\.label)[1], "Read one")
    }

    func testMcpPresetsKeepOnlyWhatTheServerOffersAndAlwaysGrantAccess() throws {
        let info = try decodeFixture(JSONValue.self, #"""
        {"endpoint": "https://tasks.example/api/v2/mcp",
         "presets": {"read_only": {"tasks": ["read_all", "read_one"], "labels": ["read_all"], "gone": ["read_all"]},
                     "typed": {"tasks": ["read_all", "update"]},
                     "full": {"*": "*"}}}
        """#)
        let connection = try XCTUnwrap(McpConnection(info))
        XCTAssertEqual(connection.endpoint, "https://tasks.example/api/v2/mcp")
        let available = try decodeFixture(JSONValue.self, routes)

        let readOnly = connection.permissions(for: .readOnly, routes: available)
        XCTAssertEqual(readOnly["tasks"], ["read_all", "read_one"])
        XCTAssertNil(readOnly["gone"], "a group the server does not list is dropped")
        XCTAssertEqual(readOnly["mcp"], ["access"])

        let full = connection.permissions(for: .full, routes: available)
        XCTAssertEqual(full["labels"]?.sorted(), ["create", "read_all"])
        XCTAssertEqual(full["tasks"]?.count, 5)
    }

    func testTokenKnowsWhenItIsForMcp() throws {
        let row = try decodeFixture(JSONValue.self, #"{"id": 3, "title": "Claude", "permissions": {"mcp": ["access"]}}"#)
        XCTAssertEqual(ApiToken(row)?.isMCP, true)
        let plain = try decodeFixture(JSONValue.self, #"{"id": 4, "title": "CI", "permissions": {"tasks": ["read_all"]}}"#)
        XCTAssertEqual(ApiToken(plain)?.isMCP, false)
    }

    func testBotUsernamesGetThePrefixOnce() {
        XCTAssertEqual(BotUser.username(from: "Helper Bot"), "bot-helper-bot")
        XCTAssertEqual(BotUser.username(from: "bot-sync"), "bot-sync")
    }

    func testBotRoutesFollowTheV2Verbs() {
        XCTAssertEqual(ApiRoutes.translate(.put, "/user/bots", [:], for: .apiV2).method, .post)
        XCTAssertEqual(ApiRoutes.translate(.post, "/user/bots/7", [:], for: .apiV2).method, .put)
        XCTAssertEqual(ApiRoutes.translate(.put, "/user/bots", [:], for: .apiV1).method, .put)
        XCTAssertEqual(ApiRoutes.pin(for: "/mcp/info"), .apiV2)
    }
}
