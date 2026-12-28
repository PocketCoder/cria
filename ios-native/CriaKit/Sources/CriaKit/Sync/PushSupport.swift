import Foundation
import GRDB

extension ApiError {
    /// An op blocked on a parent that has no server id yet. Retryable, and it does not use up an attempt.
    static func blocked(_ message: String) -> ApiError {
        ApiError(status: 408, code: nil, message: message, retryable: true, dependency: true)
    }

    /// Held back until the user resolves a conflict. Waits however long that takes: it is never dead-lettered as stale.
    static let conflictBlocked = blocked("task has unresolved conflict")

    var isConflictBlock: Bool { self == ApiError.conflictBlocked }
}

extension ApiClient {
    /// Sends the request and treats 404 as success (the entity is already gone). Other errors throw.
    func performIgnoring404(_ method: HTTPMethod, _ path: String, body: (any Encodable & Sendable)? = nil) async throws {
        do {
            try await perform(method, path, body: body)
        } catch let error as ApiError where error.status == 404 {
            return
        }
    }
}

extension Dictionary where Key == String, Value == Any {
    func string(_ keys: String...) -> String? {
        for key in keys { if let value = self[key] as? String { return value } }
        return nil
    }

    func int(_ keys: String...) -> Int? {
        for key in keys { if let value = self[key] as? Int { return value } }
        return nil
    }
}

/// A row about to be pushed, soft-deleted ones included. `lastSynced` is the conflict baseline, nil when the table has none.
struct PushItem<Record> {
    var record: Record
    let deleted: Bool
    var lastSynced: String?
}

/// Reads a cached server id from a create op's payload (see `CriaStore.cacheCreateResponse`).
func cachedCreateResponse(_ payload: String) -> Int? {
    guard let object = try? JSONSerialization.jsonObject(with: Data(payload.utf8)) as? [String: Any] else { return nil }
    return object["_cachedServerId"] as? Int
}

/// The server id in an item's raw JSON (see `ApiClient.recoverCreate`).
func createdServerId(_ raw: Data) throws -> Int {
    struct Identified: Decodable { let id: Int }
    return try JSONDecoder().decode(Identified.self, from: raw).id
}

/// Equality for conflict checks. The server writes the same instant in different forms depending on the request
/// (an update echoes the offset it was sent, a read uses the server's zone), and "no date" as null or the
/// 0001-01-01 sentinel, so dates compare as instants; a missing description equals an empty one. Text comparison
/// raised a conflict on every second edit of a task with a date.
func conflictValuesEqual(field: String, _ lhs: Any?, _ rhs: Any?) -> Bool {
    if field.hasSuffix("_date") || field == "done_at" {
        let left = normaliseDate(lhs as? String).flatMap { DueDates.parse($0) }
        let right = normaliseDate(rhs as? String).flatMap { DueDates.parse($0) }
        return left == right
    }
    if field == "description" {
        return ((lhs as? String) ?? "") == ((rhs as? String) ?? "")
    }
    if field == "hex_color" {
        func color(_ value: Any?) -> String { ((value as? String) ?? "").replacingOccurrences(of: "#", with: "").lowercased() }
        return color(lhs) == color(rhs)
    }
    return jsonValuesEqual(lhs, rhs)
}

func jsonValuesEqual(_ lhs: Any?, _ rhs: Any?) -> Bool {
    let left = lhs ?? NSNull()
    let right = rhs ?? NSNull()
    return (left as AnyObject).isEqual(right)
}

extension CriaStore {
    /// Pre-push divergence check. Compares the server's current payload with the `last_synced` snapshot on the
    /// conflict fields; on a difference records a conflict and returns true, and the caller must abort the push so
    /// the user can resolve before the server's version is overwritten. Ported from `checkDivergence`.
    func checkDivergence(lastSynced: String?, serverPayload: Data, fields: [String], entityType: String, localId: String) throws -> Bool {
        guard let lastSynced,
              let before = try? JSONSerialization.jsonObject(with: Data(lastSynced.utf8)) as? [String: Any],
              let after = try? JSONSerialization.jsonObject(with: serverPayload) as? [String: Any] else { return false }
        let diverged = fields.filter { !conflictValuesEqual(field: $0, before[$0], after[$0]) }
        guard !diverged.isEmpty else { return false }
        let fieldsJSON = String(bytes: try JSONSerialization.data(withJSONObject: diverged), encoding: .utf8) ?? ""
        let remoteText = String(bytes: serverPayload, encoding: .utf8) ?? ""
        try userWrite(announcing: [.conflicts]) { connection in
            try connection.execute(sql: """
                INSERT INTO conflicts (entity_type, entity_local_id, fields, local_snapshot, remote_snapshot, detected_at)
                VALUES (?, ?, ?, ?, ?, ?)
                """, arguments: [entityType, localId, fieldsJSON, lastSynced, remoteText, isoNow()])
        }
        return true
    }

    /// Reads the server's copy at `path` before an update overwrites it. True when it changed since the last sync: a
    /// conflict is recorded, and the caller must stop so the user can merge the two in the conflict sheet. Throws when
    /// the server's copy cannot be read, so the edit stays queued and is checked again rather than sent blind.
    func serverCopyDiverged(_ api: ApiClient, path: String, lastSynced: String?, fields: [String], for op: OutboxRow) async throws -> Bool {
        guard let lastSynced else { return false }
        let current = try await api.send(.get, path)
        try current.requireSuccess()
        guard (try? JSONSerialization.jsonObject(with: current.data)) is [String: Any] else {
            throw ApiError(status: current.status, code: nil, message: "The server's copy could not be read, so this edit is waiting.",
                           retryable: true)
        }
        return try checkDivergence(
            lastSynced: lastSynced, serverPayload: current.data, fields: fields, entityType: op.entityType, localId: op.entityLocalId
        )
    }

    func hasUnresolvedConflict(entityType: String, localId: String) throws -> Bool {
        try database.writer.read { connection in
            try Bool.fetchOne(connection, sql: """
                SELECT EXISTS(SELECT 1 FROM conflicts WHERE entity_type = ? AND entity_local_id = ? AND resolved_at IS NULL)
                """, arguments: [entityType, localId]) ?? false
        }
    }
}
