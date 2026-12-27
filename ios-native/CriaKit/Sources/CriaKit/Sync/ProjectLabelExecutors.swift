import Foundation
import GRDB

/// Project ops. Ported from `src/sync/push/project.ts`. Unlike the TypeScript body, `is_favorite` is always sent:
/// Vikunja's project POST replaces the whole object (AGENTS.md), so omitting it would un-favourite on the server.
public struct ProjectExecutor: OutboxExecutor {
    public init() {}

    private static let select = """
        SELECT \(CriaStore.projectColumns), deleted, last_synced FROM projects WHERE local_id = ?
        """

    /// The whole project, because the server's update writes every column it is given and blanks the ones left out.
    /// `identifier` is therefore always sent (empty when there is none). `description` is the exception upstream:
    /// the server skips an empty one, so a cleared description cannot be pushed and comes back on the next pull.
    func body(_ project: ProjectRecord, store: CriaStore) throws -> JSONBody {
        var body: JSONBody = [
            "title": .string(project.title),
            "is_archived": .bool(project.isArchived),
            "is_favorite": .bool(project.isFavorite),
            "identifier": .string(project.identifier ?? "")
        ]
        if let description = project.description { body["description"] = .string(description) }
        if let color = stripHash(project.hexColor) { body["hex_color"] = .string(color) }
        if let position = project.position { body["position"] = .number(position) }
        if let parent = try parentProjectId(project, store: store) { body["parent_project_id"] = .number(Double(parent)) }
        return body
    }

    /// The parent's server id. A synced project the user moved to the top level sends an explicit 0: newer servers
    /// leave the parent alone when the field is missing. Only sent when the old parent is a project this device
    /// knows, so a shared sub-project whose parent is not visible here is never detached by an unrelated edit.
    private func parentProjectId(_ project: ProjectRecord, store: CriaStore) throws -> Int? {
        if let parent = project.parentLocalId {
            return try store.pushInt("SELECT server_id FROM projects WHERE local_id = ?", parent)
        }
        guard project.serverId != nil,
              let row = try store.pushRow("SELECT last_synced FROM projects WHERE local_id = ?", project.localId) else { return nil }
        let lastSynced: String? = row["last_synced"]
        guard let lastSynced,
              let object = try? JSONSerialization.jsonObject(with: Data(lastSynced.utf8)) as? [String: Any],
              let oldParent = object["parent_project_id"] as? Int, oldParent > 0 else { return nil }
        let known = try store.database.writer.read { connection in
            try Bool.fetchOne(
                connection, sql: "SELECT EXISTS(SELECT 1 FROM projects WHERE server_id = ? AND deleted = 0)", arguments: [oldParent]
            ) ?? false
        }
        return known ? 0 : nil
    }

    public func execute(_ op: OutboxRow, api: ApiClient, store: CriaStore) async throws {
        guard let row = try store.pushRow(Self.select, op.entityLocalId) else { return }
        let item = PushItem(record: ProjectRecord(row: row), deleted: row["deleted"], lastSynced: row["last_synced"])
        switch try op.operation() {
        case .create: try await create(op, item, api, store)
        case .update: try await update(op, item, api, store)
        case .delete: try await delete(item.record, api, store)
        case .upload, .add, .remove: throw op.unsupported
        }
    }

    private func create(_ op: OutboxRow, _ item: PushItem<ProjectRecord>, _ api: ApiClient, _ store: CriaStore) async throws {
        let project = item.record
        if item.deleted {
            try store.removeProjectLocally(localId: project.localId)
            return
        }
        if project.serverId != nil { return }
        if let cached = cachedCreateResponse(op.payload) {
            try store.markCreated(table: "projects", localId: project.localId, serverId: cached, updatedAt: nil,
                                  onlyIfUnchangedSince: nil, announcing: .projects)
            return
        }
        let found = try await api.recoverCreate(op, text: project.title, table: "projects", in: store, path: "/projects",
                                                query: ["is_archived": "true"])
        let (created, raw) = try await serverCopy(ProjectResponse.self, found: found) {
            try await api.send(.put, "/projects", body: try body(project, store: store))
        }
        try store.cacheCreateResponse(opId: op.id, payload: op.payload, serverId: created.id)
        try store.markCreated(table: "projects", localId: project.localId, serverId: created.id, updatedAt: created.updated,
                              onlyIfUnchangedSince: project.updatedAt, lastSynced: raw, announcing: .projects)
    }

    private func update(_ op: OutboxRow, _ item: PushItem<ProjectRecord>, _ api: ApiClient, _ store: CriaStore) async throws {
        let project = item.record
        if item.deleted { return }
        guard let serverId = project.serverId else { throw ApiError.blocked("Cannot update a project without server id") }
        if try store.hasUnresolvedConflict(entityType: op.entityType, localId: project.localId) { throw ApiError.conflictBlocked }
        if try await store.serverCopyDiverged(
            api, path: "/projects/\(serverId)", lastSynced: item.lastSynced, fields: CriaStore.projectConflictFields, for: op
        ) { return }
        let reply = try await api.send(.post, "/projects/\(serverId)", body: try body(project, store: store))
        let (updated, raw) = try serverCopy(ProjectResponse.self, reply)
        try store.markPushed(table: "projects", localId: project.localId, updatedAt: updated.updated,
                             onlyIfUnchangedSince: project.updatedAt, lastSynced: raw, announcing: .projects)
    }

    private func delete(_ project: ProjectRecord, _ api: ApiClient, _ store: CriaStore) async throws {
        if let serverId = project.serverId {
            try await api.performIgnoring404(.delete, "/projects/\(serverId)")
        }
        try store.removeProjectLocally(localId: project.localId)
    }
}

extension CriaStore {
    func removeProjectLocally(localId: String) throws {
        try userWrite(announcing: [.projects, .tasks]) { connection in
            // Prune relations before the tasks: the subquery needs those rows to still exist.
            try connection.execute(sql: """
                DELETE FROM task_relations
                 WHERE task_local_id IN (SELECT local_id FROM tasks WHERE project_local_id = ?)
                    OR other_task_local_id IN (SELECT local_id FROM tasks WHERE project_local_id = ?)
                """, arguments: [localId, localId])
            try CriaStore.deleteCommentsOfProject(connection, projectLocalId: localId)
            try connection.execute(sql: "DELETE FROM tasks WHERE project_local_id = ?", arguments: [localId])
            try connection.execute(sql: "DELETE FROM projects WHERE local_id = ?", arguments: [localId])
        }
    }
}

/// Label ops. Ported from `src/sync/push/label.ts`.
public struct LabelExecutor: OutboxExecutor {
    public init() {}

    private static let select = """
        SELECT \(CriaStore.labelColumns), deleted, last_synced FROM labels WHERE local_id = ?
        """

    func body(_ label: LabelRecord) -> JSONBody {
        var body: JSONBody = ["title": .string(label.title)]
        if let description = label.description { body["description"] = .string(description) }
        if let color = stripHash(label.hexColor) { body["hex_color"] = .string(color) }
        return body
    }

    public func execute(_ op: OutboxRow, api: ApiClient, store: CriaStore) async throws {
        guard let row = try store.pushRow(Self.select, op.entityLocalId) else { return }
        let item = PushItem(record: LabelRecord(row: row), deleted: row["deleted"], lastSynced: row["last_synced"])
        switch try op.operation() {
        case .create: try await create(op, item, api, store)
        case .update: try await update(op, item, api, store)
        case .delete: try await delete(item.record, api, store)
        case .upload, .add, .remove: throw op.unsupported
        }
    }

    private func create(_ op: OutboxRow, _ item: PushItem<LabelRecord>, _ api: ApiClient, _ store: CriaStore) async throws {
        let label = item.record
        if item.deleted {
            try store.dropRow(table: "labels", localId: label.localId, announcing: [.labels])
            return
        }
        if label.serverId != nil { return }
        if let cached = cachedCreateResponse(op.payload) {
            try store.markCreated(table: "labels", localId: label.localId, serverId: cached, updatedAt: nil,
                                  onlyIfUnchangedSince: nil, announcing: .labels)
            return
        }
        let found = try await api.recoverCreate(op, text: label.title, table: "labels", in: store, path: "/labels")
        let (created, raw) = try await serverCopy(LabelResponse.self, found: found) {
            try await api.send(.put, "/labels", body: body(label))
        }
        try store.cacheCreateResponse(opId: op.id, payload: op.payload, serverId: created.id)
        try store.markCreated(table: "labels", localId: label.localId, serverId: created.id, updatedAt: created.updated,
                              onlyIfUnchangedSince: label.updatedAt, lastSynced: raw, announcing: .labels)
    }

    private func update(_ op: OutboxRow, _ item: PushItem<LabelRecord>, _ api: ApiClient, _ store: CriaStore) async throws {
        let label = item.record
        if item.deleted { return }
        guard let serverId = label.serverId else { throw ApiError.blocked("Cannot update a label without server id") }
        if try store.hasUnresolvedConflict(entityType: op.entityType, localId: label.localId) { throw ApiError.conflictBlocked }
        if try await store.serverCopyDiverged(
            api, path: "/labels/\(serverId)", lastSynced: item.lastSynced, fields: CriaStore.labelConflictFields, for: op
        ) { return }
        let reply = try await api.send(.post, "/labels/\(serverId)", body: body(label))
        let (updated, raw) = try serverCopy(LabelResponse.self, reply)
        try store.markPushed(table: "labels", localId: label.localId, updatedAt: updated.updated,
                             onlyIfUnchangedSince: label.updatedAt, lastSynced: raw, announcing: .labels)
    }

    private func delete(_ label: LabelRecord, _ api: ApiClient, _ store: CriaStore) async throws {
        if let serverId = label.serverId {
            try await api.performIgnoring404(.delete, "/labels/\(serverId)")
        }
        try store.dropRow(table: "labels", localId: label.localId, announcing: [.labels, .tasks],
                          also: [("DELETE FROM task_labels WHERE label_local_id = ?", [label.localId])])
    }
}

/// A create's result: the item an earlier, unanswered attempt left on the server, else the reply to sending it now.
private func serverCopy<T: Decodable>(
    _ type: T.Type, found: Data?, send: () async throws -> ApiResponse
) async throws -> (T, String) {
    guard let found else { return try serverCopy(type, try await send()) }
    return (try JSONDecoder().decode(type, from: found), String(bytes: found, encoding: .utf8) ?? "")
}

/// The decoded server reply and its raw JSON, which becomes the row's `last_synced` (the conflict baseline).
private func serverCopy<T: Decodable>(_ type: T.Type, _ response: ApiResponse) throws -> (T, String) {
    (try response.decoded(type), String(bytes: response.data, encoding: .utf8) ?? "")
}
