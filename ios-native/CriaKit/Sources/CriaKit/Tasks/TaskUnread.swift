import Foundation
import GRDB

/// Read and unread tasks (Vikunja 1.0.0-rc-3 and later). The server marks a task unread for everyone but the author
/// when someone comments; the client reads the flag with `expand=is_unread` on the task list and clears it with
/// `POST /tasks/{id}/read` (v2: `PUT`). There is no "mark unread" endpoint, and link shares have no unread state.
extension CriaStore {
    /// Stores the server's flag when the response carried one (nil: the request did not ask). Silent: sync path.
    static func writeUnread(_ connection: Database, _ payload: TaskResponse, localId: String) throws {
        guard let unread = payload.isUnread else { return }
        try connection.execute(
            sql: "UPDATE tasks SET is_unread = ? WHERE local_id = ? AND is_unread != ?", arguments: [unread, localId, unread]
        )
    }

    /// Unread tasks, newest change first within the usual order.
    func unreadTasks(includeDone: Bool) throws -> [TaskRecord] {
        let doneClause = includeDone ? "" : "AND done = 0"
        return try database.writer.read { connection in
            try Row.fetchAll(connection, sql: """
                SELECT \(CriaStore.taskColumns) FROM tasks
                 WHERE is_unread = 1 AND deleted = 0 \(doneClause)
                 ORDER BY \(CriaStore.taskOrder)
                """).map(TaskRecord.init(row:))
        }
    }

    /// How many open tasks are unread, for the sidebar and Browse counts.
    public func unreadTaskCount() throws -> Int {
        try database.writer.read { connection in
            try Int.fetchOne(connection, sql: "SELECT COUNT(*) FROM tasks WHERE is_unread = 1 AND deleted = 0 AND done = 0") ?? 0
        }
    }

    /// Clears the flag here, at once, so the dot goes as the task opens. Returns the server id to tell the server,
    /// or nil when the task was not unread (nothing to send).
    @discardableResult
    public func markTaskReadLocally(localId: String) throws -> Int? {
        let serverId = try database.writer.read { connection in
            try Int.fetchOne(
                connection, sql: "SELECT server_id FROM tasks WHERE local_id = ? AND is_unread = 1", arguments: [localId]
            )
        }
        guard let serverId else { return nil }
        try userWrite(announcing: [.tasks]) { connection in
            try connection.execute(sql: "UPDATE tasks SET is_unread = 0 WHERE local_id = ?", arguments: [localId])
        }
        return serverId
    }
}

public extension ApiClient {
    /// Clears the signed-in user's unread state for a task. Idempotent on the server.
    func markTaskRead(serverId: Int) async throws {
        try await perform(.post, "/tasks/\(serverId)/read")
    }
}

/// Opening a task marks it read: locally at once, then on the server. A failed send is not queued: the next full
/// task read brings the dot back and the next open tries again.
public enum TaskReadMarker {
    public static func markRead(taskLocalId: String, store: CriaStore, api: ApiClient) {
        guard !LinkShareSessionFlag.isActive(),
              let serverId = try? store.markTaskReadLocally(localId: taskLocalId) else { return }
        Task { try? await api.markTaskRead(serverId: serverId) }
    }
}

/// Servers that refused `expand=is_unread` this session (older than 1.0.0-rc-3), so the pull stops asking.
final class UnreadExpandSupport: @unchecked Sendable {
    static let shared = UnreadExpandSupport()
    private let lock = NSLock()
    private var unsupported: Set<String> = []

    func isUnsupported(_ base: String) -> Bool { lock.withLock { unsupported.contains(base) } }
    func markUnsupported(_ base: String) { lock.withLock { _ = unsupported.insert(base) } }
    func reset() { lock.withLock { unsupported = [] } }
}

extension Puller {
    /// `GET /tasks` (all pages), asking for `is_unread` where the server can answer it. A server that refuses the
    /// expand (400, or 422 from a v2 validator) is remembered and asked again without it.
    func fetchTaskList(query: [String: String] = [:]) async throws -> (raws: [Data], unreadKnown: Bool) {
        guard !LinkShareSessionFlag.isActive(), let base = await api.serverBase(),
              !UnreadExpandSupport.shared.isUnsupported(base) else {
            return (try await api.fetchAllPages("/tasks", query: query, complete: true), false)
        }
        var asking = query
        asking["expand"] = "is_unread"
        do {
            return (try await api.fetchAllPages("/tasks", query: asking, complete: true), true)
        } catch let error as ApiError where error.status == 400 || error.status == 422 {
            UnreadExpandSupport.shared.markUnsupported(base)
            return (try await api.fetchAllPages("/tasks", query: query, complete: true), false)
        }
    }
}
