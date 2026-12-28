import Foundation

/// How an MCP client (an AI assistant) reaches Vikunja: the endpoint to paste in, and the permission presets the
/// server suggests. From `GET /api/v2/mcp/info`, Vikunja 2.7.0 and later; an older server answers 404.
public struct McpConnection: Equatable, Sendable {
    public enum Preset: String, CaseIterable, Sendable, Identifiable {
        case readOnly = "read_only", typed, full
        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .readOnly: "Read only"
            case .typed: "Read and edit"
            case .full: "Everything"
            }
        }
    }

    public let endpoint: String
    /// Group to permissions for each preset the server names. `full` is "*" on the server and stays empty here.
    public let presets: [String: [String: [String]]]

    public init?(_ info: JSONValue) {
        guard let endpoint = info["endpoint"]?.stringValue, !endpoint.isEmpty else { return nil }
        self.endpoint = endpoint
        var presets: [String: [String: [String]]] = [:]
        for (name, value) in info["presets"]?.objectValue ?? [:] {
            presets[name] = (value.objectValue ?? [:]).compactMapValues { $0.arrayValue?.compactMap(\.stringValue) }
        }
        self.presets = presets
    }

    /// The token permissions for a preset. The server rejects "*" and unknown names, so `full` is every permission
    /// `/routes` lists and the others keep only what it lists; `mcp` `access` is always included.
    public func permissions(for preset: Preset, routes: JSONValue) -> [String: [String]] {
        let available = ApiTokenPermissions.everything(fromRoutes: routes)
        var result: [String: [String]] = [:]
        if preset == .full {
            result = available
        } else {
            for (group, names) in presets[preset.rawValue] ?? [:] {
                let allowed = available[group].map { offered in names.filter(offered.contains) } ?? []
                if !allowed.isEmpty { result[group] = allowed }
            }
        }
        result["mcp"] = ["access"]
        return result
    }
}

public extension ApiClient {
    func mcpConnection() async throws -> McpConnection? {
        let info: JSONValue = try await get("/mcp/info")
        return McpConnection(info)
    }
}
