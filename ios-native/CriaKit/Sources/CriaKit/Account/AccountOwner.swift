import Foundation
import GRDB

/// Who a sign-in, or a database, belongs to.
public struct AccountIdentity: Equatable, Sendable {
    /// Host, port and path, without the scheme.
    public let server: String
    /// The user id, or the share behind a link-share session. Nil for a sign-in stored by an older version.
    public let account: String?

    public init(serverURL: String, account: String?) {
        let base = normalizeBase(serverURL)
        let address = base.range(of: "://").map { String(base[$0.upperBound...]) } ?? base
        server = address.lowercased()
        self.account = account
    }

    public init(_ credentials: Credentials) {
        self.init(serverURL: credentials.serverURL, account: credentials.account)
    }
}

/// What to do with the data on this device when `AccountIdentity` signs in.
public enum AccountDecision: Equatable, Sendable {
    /// Same account, or data nobody else can lose: carry on.
    case proceed
    /// Another account's data with nothing unsent in it: the server has it all, so start afresh.
    case replace
    /// Unsent changes that belong to another account, or (`ownerKnown` false, data from an older version) may do.
    /// They must not be sent as this account; the user decides.
    case ask(unsent: Int, server: String?, ownerKnown: Bool)
}

extension CriaStore {
    public func accountDecision(for identity: AccountIdentity) throws -> AccountDecision {
        try database.writer.read { connection in
            let row = try Row.fetchOne(connection, sql: "SELECT server, account FROM account_owner WHERE id = 1")
            let server: String? = row?["server"]
            let account: String? = row?["account"]
            let differs = server.map { $0 != identity.server } ?? false
                || (account != nil && identity.account != nil && account != identity.account)
            // A sign-in made by this version names its account; one it cannot be compared with stays unsure.
            let unsure = !differs && account == nil && identity.account != nil
            guard differs || unsure else { return .proceed }
            let unsent = try Int.fetchOne(connection, sql: """
                SELECT (SELECT COUNT(*) FROM outbox) + (SELECT COUNT(*) FROM outbox_dead_letter)
                     + (SELECT COUNT(*) FROM conflicts WHERE resolved_at IS NULL)
                """) ?? 0
            if unsent > 0 { return .ask(unsent: unsent, server: server, ownerKnown: differs) }
            return differs ? .replace : .proceed
        }
    }

    /// Records the account this database now belongs to. Never replaces a known account with an unknown one.
    public func claim(for identity: AccountIdentity) throws {
        try database.writer.write { connection in
            try connection.execute(sql: """
                INSERT INTO account_owner (id, server, account) VALUES (1, ?, ?)
                ON CONFLICT (id) DO UPDATE SET server = excluded.server, account = COALESCE(excluded.account, account)
                """, arguments: [identity.server, identity.account])
        }
    }
}

extension CriaDatabase {
    /// Closes the file so it can be deleted. Only when nothing else in this process still uses it.
    public func close() throws { try writer.close() }
}
