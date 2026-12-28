import Foundation

public struct PermissionOption: Equatable, Sendable {
    public let id: String
    public let label: String
}

public struct PermissionGroup: Equatable, Sendable {
    public let group: String
    public let permissions: [PermissionOption]
}

/// Ported from `src/lib/apiTokenPermissions.ts`.
public enum ApiTokenPermissions {
    private static let standard: [(id: String, label: String)] = [
        ("read_all", "Read all"), ("create", "Create"), ("update", "Update"), ("delete", "Delete")
    ]

    /// Permission groups from the `/routes` response, sorted by group name. Each group gets the four standard
    /// permissions. Accepts the array shape the TS client types and the plain object the server sends.
    public static func groups(fromRoutes routes: JSONValue) -> [PermissionGroup] {
        var seen = Set<String>()
        var keys: [String] = []
        let entries: [JSONValue] = routes.arrayValue ?? [routes]
        for entry in entries {
            for key in (entry.objectValue ?? [:]).keys.sorted() where seen.insert(key).inserted {
                keys.append(key)
            }
        }
        return keys.sorted { $0.localizedCompare($1) == .orderedAscending }.map { key in
            // The server lists each group's real permissions (`mcp` has only `access`); an empty group gets the
            // standard four.
            let named = entries.flatMap { ($0[key]?.objectValue ?? [:]).keys }
            let ids = named.isEmpty ? standard.map(\.id) : ordered(Set(named))
            return PermissionGroup(group: key, permissions: ids.map { PermissionOption(id: "\(key):\($0)", label: label(for: $0)) })
        }
    }

    /// Read all, read one, create, update, delete, then anything else alphabetically.
    private static func ordered(_ names: Set<String>) -> [String] {
        let known = ["read_all", "read_one", "create", "update", "delete"]
        return known.filter(names.contains) + names.subtracting(known).sorted()
    }

    /// `read_all` reads "Read all".
    static func label(for permission: String) -> String {
        if let known = standard.first(where: { $0.id == permission }) { return known.label }
        let words = permission.replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    /// Every permission the routes list, as a token body: what MCP's Full preset grants.
    public static func everything(fromRoutes routes: JSONValue) -> [String: [String]] {
        permissions(fromSelection: groups(fromRoutes: routes).flatMap { $0.permissions.map(\.id) })
    }

    /// `["tasks:read_all", "tasks:create"]` becomes `["tasks": ["read_all", "create"]]`. Ids without a colon are dropped.
    public static func permissions(fromSelection selected: [String]) -> [String: [String]] {
        var result: [String: [String]] = [:]
        for identifier in selected {
            guard let colon = identifier.firstIndex(of: ":") else { continue }
            let group = String(identifier[..<colon])
            let permission = String(identifier[identifier.index(after: colon)...])
            result[group, default: []].append(permission)
        }
        return result
    }
}

public struct ApiToken: Equatable, Sendable, Identifiable {
    public let id: Int
    public let title: String
    /// Only present in the create response; the server never shows it again.
    public let token: String?
    public let created: String?
    public let expiresAt: String?
    /// Group to permission names, as granted.
    public let permissions: [String: [String]]

    /// A token an MCP client uses: Vikunja lets a token reach `/api/v2/mcp` only with `mcp` `access`.
    public var isMCP: Bool { permissions["mcp"]?.contains("access") == true }

    init?(_ row: JSONValue) {
        guard let id = row["id"]?.intValue else { return nil }
        self.id = id
        title = row["title"]?.stringValue ?? ""
        token = row["token"]?.stringValue
        created = row["created"]?.stringValue
        expiresAt = normaliseDate(row["expires_at"]?.stringValue)
        permissions = (row["permissions"]?.objectValue ?? [:]).mapValues { ($0.arrayValue ?? []).compactMap(\.stringValue) }
    }
}

public extension ApiClient {
    /// The signed-in user's tokens, or with `ownerId` those of one of their bots.
    func apiTokens(ownerId: Int? = nil) async throws -> [ApiToken] {
        let rows: [JSONValue]? = try await get("/tokens", query: ownerId.map { ["owner_id": String($0)] } ?? [:])
        return (rows ?? []).compactMap(ApiToken.init)
    }

    /// `expiresAt` is an ISO 8601 string. `permissions` come from `ApiTokenPermissions.permissions(fromSelection:)`.
    /// With `ownerId` the token belongs to that bot (one of the user's own).
    func createApiToken(
        title: String, expiresAt: String, permissions: [String: [String]], ownerId: Int? = nil
    ) async throws -> ApiToken? {
        var body: JSONBody = [
            "title": .string(title),
            "expires_at": .string(expiresAt),
            "permissions": .object(permissions.mapValues { JSONValue.array($0.map { JSONValue.string($0) }) })
        ]
        if let ownerId { body["owner_id"] = .number(Double(ownerId)) }
        let row: JSONValue = try await put("/tokens", body: body)
        return ApiToken(row)
    }

    func deleteApiToken(id: Int) async throws {
        try await perform(.delete, "/tokens/\(id)")
    }

    func apiRoutes() async throws -> JSONValue {
        try await get("/routes")
    }

    func changePassword(old oldPassword: String, new newPassword: String) async throws {
        let body: JSONBody = ["old_password": .string(oldPassword), "new_password": .string(newPassword)]
        try await perform(.post, "/user/password", body: body)
    }
}
