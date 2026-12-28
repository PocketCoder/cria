import Foundation
import GRDB

/// Task comment ops. Ported from `src/sync/push/comment.ts`. Server id 0 means the create has not been pushed.
public struct CommentExecutor: OutboxExecutor {
    public init() {}

    public func execute(_ op: OutboxRow, api: ApiClient, store: CriaStore) async throws {
        let localId = op.entityLocalId
        guard let row = try store.pushRow("""
            SELECT local_id, server_id, task_local_id, comment, updated_at, deleted FROM task_comments WHERE local_id = ?
            """, localId) else { return }
        let serverId: Int = row["server_id"]
        let taskLocalId: String = row["task_local_id"]
        let storedComment: String = row["comment"]
        let updatedAt: String = row["updated_at"]
        let deleted: Bool = row["deleted"]
        // Never send an inline-image placeholder whose upload has already landed.
        let serverBase = await api.serverBase() ?? ""
        let apiPrefix = await api.currentVersion().basePath
        let comment = try store.resolveUploadedPendingRefs(storedComment, serverBase: serverBase, apiPrefix: apiPrefix) ?? storedComment
        guard let taskServerId = try store.pushTaskServerId(localId: taskLocalId) else {
            if try !store.pushRowExists(table: "tasks", localId: taskLocalId) { return }
            throw ApiError.blocked("task_comment: parent task not synced yet")
        }

        let item = PushItem(record: CommentPush(serverId: serverId, taskServerId: taskServerId, comment: comment, updatedAt: updatedAt),
                            deleted: deleted)
        switch try op.operation() {
        case .create: try await create(op, item, api, store)
        case .update: try await update(op, item.record, api, store)
        case .delete: try await delete(op, item.record, api, store)
        case .upload, .add, .remove: throw op.unsupported
        }
    }

    private struct CommentPush {
        let serverId: Int
        let taskServerId: Int
        let comment: String
        let updatedAt: String
    }

    private func create(_ op: OutboxRow, _ item: PushItem<CommentPush>, _ api: ApiClient, _ store: CriaStore) async throws {
        let localId = op.entityLocalId
        if item.deleted {
            try store.dropRow(table: "task_comments", localId: localId, announcing: [.comments])
            return
        }
        if item.record.serverId != 0 { return }
        if let cached = cachedCreateResponse(op.payload) {
            try store.markCommentSynced(localId: localId, serverId: cached, updatedAt: nil, onlyIfUnchangedSince: nil)
            return
        }
        let (taskServerId, comment) = (item.record.taskServerId, item.record.comment)
        let found = try await api.recoverCreate(op, text: comment, table: "task_comments", in: store,
                                                path: "/tasks/\(taskServerId)/comments") { $0["comment"] as? String }
        let createdId: Int
        if let found {
            createdId = try createdServerId(found)
        } else {
            createdId = try await api.createComment(taskId: taskServerId, ["comment": .string(comment)]).id
        }
        try store.cacheCreateResponse(opId: op.id, payload: op.payload, serverId: createdId)
        try store.markCommentSynced(localId: localId, serverId: createdId, updatedAt: nil, onlyIfUnchangedSince: nil)
    }

    private func update(_ op: OutboxRow, _ comment: CommentPush, _ api: ApiClient, _ store: CriaStore) async throws {
        if comment.serverId == 0 { throw ApiError.blocked("Cannot update a comment without server id") }
        let updated = try await api.updateComment(
            taskId: comment.taskServerId, id: comment.serverId, ["comment": .string(comment.comment)]
        )
        try store.markCommentSynced(
            localId: op.entityLocalId, serverId: nil, updatedAt: updated.updated, onlyIfUnchangedSince: comment.updatedAt
        )
    }

    private func delete(_ op: OutboxRow, _ comment: CommentPush, _ api: ApiClient, _ store: CriaStore) async throws {
        if comment.serverId != 0 {
            try await api.performIgnoring404(.delete, "/tasks/\(comment.taskServerId)/comments/\(comment.serverId)")
        }
        try store.dropRow(table: "task_comments", localId: op.entityLocalId, announcing: [.comments])
    }
}

extension CriaStore {
    func markCommentSynced(localId: String, serverId: Int?, updatedAt: String?, onlyIfUnchangedSince: String?) throws {
        let now = isoNow()
        try userWrite(announcing: [.comments]) { connection in
            var columns: [(name: String, value: (any DatabaseValueConvertible)?)] = [("synced_at", now)]
            if let serverId { columns.append(("server_id", serverId)) }
            try CriaStore.settle(
                connection,
                PushedRow(table: "task_comments", localId: localId, updatedAt: updatedAt, onlyIfUnchangedSince: onlyIfUnchangedSince),
                setting: columns
            )
        }
    }
}

public extension OutboxDrainer {
    /// Registers every entity executor. Attachment uploads join in S-37.
    func registerStandardExecutors() {
        register(.task, TaskExecutor())
        for link in [OutboxEntity.taskLabel, .taskAssignee, .taskRelation] { register(link, TaskLinkExecutor()) }
        register(.project, ProjectExecutor())
        register(.label, LabelExecutor())
        register(.view, ViewExecutor())
        register(.bucket, BucketExecutor())
        register(.taskBucket, TaskBucketExecutor())
        register(.taskPosition, TaskPositionExecutor())
        register(.taskComment, CommentExecutor())
    }
}
