import Foundation

/// A bot: a user row the signed-in user owns, which signs in only with API tokens (Vikunja 2.4.0 and later).
/// Its username always starts `bot-`.
public struct BotUser: Equatable, Sendable, Identifiable {
    public let id: Int
    public var name: String
    public var username: String
    /// 0 is active, 2 is disabled. Other values (an admin lock) are kept as they are.
    public var status: Int
    public let created: String?

    public static let usernamePrefix = "bot-"
    public var isDisabled: Bool { status == 2 }

    init?(_ row: JSONValue) {
        guard let id = row["id"]?.intValue else { return nil }
        self.id = id
        name = row["name"]?.stringValue ?? ""
        username = row["username"]?.stringValue ?? ""
        status = row["status"]?.intValue ?? 0
        created = normaliseDate(row["created"]?.stringValue)
    }

    /// "Helper Bot" or "helper" become `bot-helper`: lower case, spaces as hyphens, the prefix added once.
    public static func username(from typed: String) -> String {
        let trimmed = typed.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .replacingOccurrences(of: " ", with: "-")
        return trimmed.hasPrefix(usernamePrefix) ? trimmed : usernamePrefix + trimmed
    }
}

public extension ApiClient {
    /// The user's own bots. A server older than 2.4.0 answers 404.
    func botUsers() async throws -> [BotUser] {
        let rows: [JSONValue]? = try await get("/user/bots")
        return (rows ?? []).compactMap(BotUser.init)
    }

    func createBotUser(name: String, username: String) async throws -> BotUser? {
        let body: JSONBody = ["name": .string(name), "username": .string(BotUser.username(from: username))]
        let row: JSONValue = try await put("/user/bots", body: body)
        return BotUser(row)
    }

    /// Sends the whole bot (name, username and status): v2 replaces it, and requires `status`.
    func updateBotUser(_ bot: BotUser) async throws -> BotUser? {
        let body: JSONBody = [
            "id": .number(Double(bot.id)), "name": .string(bot.name),
            "username": .string(bot.username), "status": .number(Double(bot.status))
        ]
        let row: JSONValue = try await post("/user/bots/\(bot.id)", body: body)
        return BotUser(row)
    }

    /// Deletes the bot and everything it made.
    func deleteBotUser(id: Int) async throws {
        try await perform(.delete, "/user/bots/\(id)")
    }
}
