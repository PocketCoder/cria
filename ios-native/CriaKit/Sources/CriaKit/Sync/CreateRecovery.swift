import Foundation
import GRDB

/// Guards creates against a lost reply. When the server stores an item but its answer never arrives (a timeout on a
/// weak signal, the app killed mid-request), sending the create again would make a second one. Every create therefore
/// notes in its outbox payload that it is about to be sent; a retry that finds the note first looks on the server for
/// the item the earlier attempt may have made. Vikunja has no idempotency key, so this matches on what is known:
/// a newer id than any this device held, made since the first attempt, by this account, with the same text.
struct CreateAttempt: Equatable, Sendable {
    /// What was sent: a title, a comment's text or a file name. The row may have been edited since.
    let text: String
    /// The highest server id this device held for the type. Ids only grow, so an older item can never match.
    let newestKnownId: Int
    let sentAt: Date

    /// Allowance for the device's clock running ahead of the server's.
    static let clockSkew: TimeInterval = 10 * 60

    /// A list filter that takes in anything the attempt may have made, with the delta pull's overlap for old servers
    /// that read filter times in their own zone.
    var updatedFilter: String {
        "updated > '\(sentAt.addingTimeInterval(-Puller.deltaOverlap).formatted(.iso8601))'"
    }

    /// The oldest item in `raws` this attempt could have made.
    func match(in raws: [Data], userId: Int?, text textOf: ([String: Any]) -> String?) -> (id: Int, raw: Data)? {
        func trimmed(_ value: String) -> String { value.trimmingCharacters(in: .whitespacesAndNewlines) }
        let found = raws.compactMap { raw -> (id: Int, raw: Data)? in
            guard let object = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
                  let id = object["id"] as? Int, id > newestKnownId,
                  let value = textOf(object), trimmed(value) == trimmed(text),
                  let created = (object["created"] as? String).flatMap({ DueDates.parse($0) }),
                  created >= sentAt.addingTimeInterval(-Self.clockSkew) else { return nil }
            let author = (object["created_by"] ?? object["author"] ?? object["owner"]) as? [String: Any]
            if let userId, let authorId = author?["id"] as? Int, authorId != userId { return nil }
            return (id, raw)
        }
        return found.min { $0.id < $1.id }
    }
}

extension CriaStore {
    /// Call just before sending a create. Returns the earlier attempt when this op has been sent before without an
    /// answer; otherwise records this one and returns nil.
    func beginCreate(_ op: OutboxRow, text: String, table: String) throws -> CreateAttempt? {
        var object = op.payloadObject
        if let sent = object["_sentText"] as? String, let newest = object["_sentNewestId"] as? Int,
           let date = (object["_sentAt"] as? String).flatMap({ DueDates.parse($0) }) {
            return CreateAttempt(text: sent, newestKnownId: newest, sentAt: date)
        }
        try database.writer.write { connection in
            object["_sentText"] = text
            object["_sentNewestId"] = max(try Int.fetchOne(connection, sql: "SELECT MAX(server_id) FROM \(table)") ?? 0, 0)
            object["_sentAt"] = isoNow()
            let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
            try connection.execute(
                sql: "UPDATE outbox SET payload = ? WHERE id = ?", arguments: [String(bytes: data, encoding: .utf8) ?? "{}", op.id]
            )
        }
        return nil
    }
}

extension ApiClient {
    /// The raw JSON of the item an unanswered create left on the server, or nil when there is none and the create
    /// should be sent. A server that cannot be reached throws, so the op waits rather than risk a duplicate; one that
    /// refuses the list falls back to sending.
    func recoverCreate(
        _ op: OutboxRow, text: String, table: String, in store: CriaStore, path: String, query: [String: String] = [:],
        filteredBy scope: String? = nil, textOf: ([String: Any]) -> String? = { $0["title"] as? String }
    ) async throws -> Data? {
        guard let attempt = try store.beginCreate(op, text: text, table: table) else { return nil }
        var query = query
        if let scope { query["filter"] = "\(scope) && \(attempt.updatedFilter)" }
        do {
            let raws = try await fetchAllPages(path, query: query)
            // Only a shared list needs the author; without an answer the other checks still apply.
            let userId = try? await currentUser().id
            return attempt.match(in: raws, userId: userId, text: textOf)?.raw
        } catch let error as ApiError where !error.retryable && error.status != 401 {
            return nil
        }
    }
}
