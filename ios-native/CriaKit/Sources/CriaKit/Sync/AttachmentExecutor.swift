import Foundation
import GRDB

/// `task_attachment` `upload`: sends a queued file to the server. Ported from `src/sync/push/attachment.ts`.
///
/// Reads the bytes from the side-store, uploads them, turns the pending row into a mirror of the server attachment,
/// rewrites inline `cria://pending/{id}` references and deletes the bytes. A network error or 5xx backs off and
/// retries (the bytes stay put), a 4xx or missing bytes dead-letters, and an unsynced task is a dependency wait.
public struct AttachmentExecutor: OutboxExecutor {
    let blobs: any BlobStoring

    public init(blobs: any BlobStoring) {
        self.blobs = blobs
    }

    public func execute(_ op: OutboxRow, api: ApiClient, store: CriaStore) async throws {
        guard try op.operation() == .upload else { throw op.unsupported }
        let payload = try Self.parse(op.payloadObject)
        guard let taskServerId = try uploadTarget(payload, store) else {
            dropBytes(payload.bytesPath)
            return
        }
        let uploaded = try await upload(op, payload, taskServerId, api, store)
        let base = await api.serverBase() ?? ""
        let prefix = await api.currentVersion().basePath
        try store.finaliseAttachmentUpload(
            attachmentLocalId: payload.attachmentLocalId, taskLocalId: payload.taskLocalId, uploaded: uploaded,
            url: "\(base)\(prefix)/tasks/\(taskServerId)/attachments/\(uploaded.id)"
        )
        dropBytes(payload.bytesPath)
    }

    /// The server id of the task to attach to, or nil when there is nothing left to upload and only the bytes need
    /// tidying: the attachment was removed by the user or finalised by an earlier run that stopped before the drain
    /// deleted this op, or its task is gone or about to be.
    private func uploadTarget(_ payload: Parsed, _ store: CriaStore) throws -> Int? {
        let pending = try store.pushInt("SELECT pending FROM task_attachments WHERE local_id = ?", payload.attachmentLocalId)
        guard pending == 1 else { return nil }
        let task = try store.pushRow("SELECT server_id, deleted FROM tasks WHERE local_id = ?", payload.taskLocalId)
        guard let task, !(task["deleted"] as Bool) else {
            try store.discardPendingAttachment(localId: payload.attachmentLocalId)
            return nil
        }
        guard let taskServerId: Int = task["server_id"] else {
            throw ApiError.blocked("task_attachment: task not synced yet")
        }
        return taskServerId
    }

    /// Uploads the bytes, or reuses the reply of an earlier run: if the app dies before the op is deleted, the retry
    /// finalises from the cached reply instead of uploading the file a second time.
    private func upload(
        _ op: OutboxRow, _ payload: Parsed, _ taskServerId: Int, _ api: ApiClient, _ store: CriaStore
    ) async throws -> TaskAttachmentResponse {
        let reply: Data
        if let cached = payload.cachedUpload {
            reply = cached
        } else {
            let bytes = try queuedBytes(payload)
            reply = try await send(bytes, payload, op, taskServerId: taskServerId, api, store)
            try store.cacheUploadResult(opId: op.id, payload: op.payloadObject, uploaded: reply)
        }
        guard let uploaded = try? JSONDecoder().decode(TaskAttachmentResponse.self, from: reply) else {
            throw ApiError(status: 0, code: nil, message: "task_attachment: unreadable upload response", retryable: false)
        }
        return uploaded
    }

    /// The attachment an earlier, unanswered upload left on the server, else the result of uploading now.
    private func send(
        _ bytes: Data, _ payload: Parsed, _ op: OutboxRow, taskServerId: Int, _ api: ApiClient, _ store: CriaStore
    ) async throws -> Data {
        let found = try await api.recoverCreate(
            op, text: payload.fileName, table: "task_attachments", in: store, path: "/tasks/\(taskServerId)/attachments"
        ) { object in
            // A file of the same name but another size is a different file.
            guard let file = object["file"] as? [String: Any], file["size"] as? Int == bytes.count else { return nil }
            return file["name"] as? String
        }
        if let found { return found }
        return try await api.uploadAttachment(taskId: taskServerId, fileName: payload.fileName, mime: payload.mime, bytes: bytes)
    }

    private func queuedBytes(_ payload: Parsed) throws -> Data {
        do {
            return try blobs.read(payload.bytesPath)
        } catch is BlobMissingError {
            throw ApiError(status: 0, code: nil,
                           message: "task_attachment: the bytes of \"\(payload.fileName)\" are missing from the local store",
                           retryable: false)
        } catch {
            throw ApiError(status: 0, code: nil, message: "task_attachment: could not read queued bytes: \(error)", retryable: true)
        }
    }

    struct Parsed {
        let attachmentLocalId: String
        let taskLocalId: String
        let fileName: String
        let mime: String
        let bytesPath: String
        let cachedUpload: Data?
    }

    static func parse(_ object: [String: Any]) throws -> Parsed {
        guard let attachmentLocalId = object.string("attachmentLocalId"), let taskLocalId = object.string("taskLocalId"),
              let bytesPath = object.string("bytesPath"), let fileName = object.string("fileName") else {
            throw ApiError(status: 0, code: nil, message: "task_attachment: malformed upload payload", retryable: false)
        }
        let cached = (object["_uploaded"]).flatMap { try? JSONSerialization.data(withJSONObject: $0) }
        let mime = object.string("mime").flatMap { $0.isEmpty ? nil : $0 } ?? "application/octet-stream"
        return Parsed(attachmentLocalId: attachmentLocalId, taskLocalId: taskLocalId, fileName: fileName, mime: mime,
                      bytesPath: bytesPath, cachedUpload: cached)
    }

    /// Best effort: a leftover blob wastes disk but breaks nothing.
    private func dropBytes(_ path: String) {
        try? blobs.delete(path)
    }
}

extension CriaStore {
    func cacheUploadResult(opId: Int, payload: [String: Any], uploaded: Data) throws {
        guard let object = try? JSONSerialization.jsonObject(with: uploaded) else { return }
        var stored = payload
        stored["_uploaded"] = object
        let data = try JSONSerialization.data(withJSONObject: stored, options: [.sortedKeys])
        try database.writer.write {
            try $0.execute(sql: "UPDATE outbox SET payload = ? WHERE id = ?", arguments: [String(bytes: data, encoding: .utf8) ?? "", opId])
        }
    }
}

public extension OutboxDrainer {
    func registerAttachmentExecutor(blobs: any BlobStoring) {
        register(.taskAttachment, AttachmentExecutor(blobs: blobs))
    }
}
