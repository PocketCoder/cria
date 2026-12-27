#if DEBUG
import Foundation

/// A pretend Vikunja server for marketing screenshots: it answers the app's own requests from `DemoContent`, so every
/// screen runs its real sync and display code with no account and no network. Debug builds only.
public struct DemoServer: HTTPTransport {
    /// PNG bytes by name: `cover-<attachment id>` and `background-<project id>`.
    public typealias Artwork = @Sendable (String) -> Data?

    /// A reserved name (RFC 2606): nothing is ever sent to it, as this transport answers in place of the network.
    public static let address = "https://vikunja.example"
    public static var credentials: Credentials { Credentials(serverURL: address, token: "demo", authMethod: .token) }

    private let now: Date
    private let artwork: Artwork

    public init(now: Date = Date(), artwork: @escaping Artwork = { _ in nil }) {
        self.now = now
        self.artwork = artwork
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        guard let url = request.url else { throw NetworkError("Demo request without a URL") }
        let isRead = (request.httpMethod ?? "GET") == "GET"
        let segments = (ApiPaths.path(after: url.path()) ?? "").split(separator: "/").map(String.init)
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        // Writes (marking a task read, say) are accepted and forgotten.
        let answer = isRead ? try body(segments, query: query) : (Data("{}".utf8), "application/json")
        let headers = ["Content-Type": answer?.1 ?? "application/json", "x-pagination-total-pages": "1"]
        guard let response = HTTPURLResponse(
            url: url, statusCode: answer == nil ? 404 : 200, httpVersion: "HTTP/1.1", headerFields: headers
        ) else { throw NetworkError("Demo response could not be built") }
        return (answer?.0 ?? Data("{}".utf8), response)
    }

    /// The body and content type for a path under `/api/v1`, or nil for "not found".
    private func body(_ path: [String], query: [URLQueryItem]) throws -> (Data, String)? {
        if let image = imageName(path) { return artwork(image).map { ($0, "image/png") } }
        guard let object = json(path, query: query) else { return nil }
        return (try JSONSerialization.data(withJSONObject: object), "application/json")
    }

    private func imageName(_ path: [String]) -> String? {
        if path.count == 4, path[0] == "tasks", path[2] == "attachments" { return "cover-\(path[3])" }
        if path.count == 3, path[0] == "projects", path[2] == "background" { return "background-\(path[1])" }
        return nil
    }

    private func json(_ path: [String], query: [URLQueryItem]) -> Any? {
        switch path.first {
        // Below 2.7.0, so the client talks v1, whose lists are plain arrays.
        case "info": return ["version": "v1.1.0"]
        case "user" where path.count == 1: return DemoContent.user
        case "labels": return DemoContent.labels.map(\.json)
        case "notifications", "teams", "users": return [Any]()
        case "tasks": return tasks(path)
        case "projects": return projects(path, query: query)
        default: return nil
        }
    }

    private func tasks(_ path: [String]) -> Any? {
        // Newest first: a relation is linked as its task is stored, so the tasks that parents and blockers point to (which
        // have higher ids) have to be stored before them.
        if path.count == 1 { return DemoContent.tasks.sorted { $0.id > $1.id }.map { $0.json(now: now) } }
        guard path.count == 2, let task = DemoContent.tasks.first(where: { "\($0.id)" == path[1] }) else { return nil }
        return task.json(now: now)
    }

    private func projects(_ path: [String], query: [URLQueryItem]) -> Any? {
        if path.count == 1 { return DemoContent.projects.map(\.json) }
        guard let project = DemoContent.projects.first(where: { "\($0.id)" == path[1] }) else { return nil }
        switch path.count {
        case 2: return project.json
        case 3 where path[2] == "views": return project.views
        case 3 where ["users", "teams", "shares"].contains(path[2]): return [Any]()
        case 5 where path[4] == "buckets": return project.buckets
        case 5 where path[4] == "tasks": return tasks(in: project, query: query)
        default: return nil
        }
    }

    /// A view's tasks, one column at a time when the client asks with `filter=bucket_id = N`.
    private func tasks(in project: DemoProject, query: [URLQueryItem]) -> Any {
        let all = DemoContent.tasks.filter { $0.project == project.id }
        let bucket = query.first { $0.name == "filter" }?.value?.split(separator: " ").last.flatMap { Int($0) }
        let shown = bucket.map { wanted in all.filter { project.bucketId($0.column) == wanted } } ?? all
        return shown.map { $0.json(now: now) }
    }
}
#endif
