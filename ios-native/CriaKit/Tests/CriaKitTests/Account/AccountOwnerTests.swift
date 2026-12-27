import XCTest
@testable import CriaKit

/// Local data and queued changes belong to one account, and must never be used with another.
final class AccountOwnerTests: XCTestCase {
    private let mine = AccountIdentity(serverURL: "https://a.example/", account: "1")
    private let other = AccountIdentity(serverURL: "https://b.example", account: "1")

    private func queueDelete(_ store: CriaStore) throws {
        try seedProject(store)
        try store.deleteTask(localId: try seedSyncedTask(store, serverId: 10, title: "T"))
    }

    func testTheSameAccountCarriesOnWithItsQueue() throws {
        let store = try makeStore()
        try queueDelete(store)
        try store.claim(for: mine)
        XCTAssertEqual(try store.accountDecision(for: mine), .proceed)
        XCTAssertEqual(try store.accountDecision(for: AccountIdentity(serverURL: "http://A.example", account: "1")), .proceed)
    }

    func testAnotherServerOrUserWithUnsentChangesAsks() throws {
        let store = try makeStore()
        try queueDelete(store)
        try store.claim(for: mine)
        let expected = AccountDecision.ask(unsent: 1, server: "a.example", ownerKnown: true)
        XCTAssertEqual(try store.accountDecision(for: other), expected)
        XCTAssertEqual(try store.accountDecision(for: AccountIdentity(serverURL: "https://a.example", account: "2")), expected)
    }

    func testAnotherAccountWithNothingUnsentReplaces() throws {
        let store = try makeStore()
        try seedProject(store)
        try store.claim(for: mine)
        XCTAssertEqual(try store.accountDecision(for: other), .replace)
    }

    /// Data from before the owner was recorded: an existing session claims it, a new sign-in asks only if it matters.
    func testDataFromAnOlderVersion() throws {
        let store = try makeStore()
        XCTAssertEqual(try store.accountDecision(for: mine), .proceed)
        try queueDelete(store)
        XCTAssertEqual(try store.accountDecision(for: mine), .ask(unsent: 1, server: nil, ownerKnown: false))
        let stored = AccountIdentity(serverURL: "https://a.example", account: nil)
        XCTAssertEqual(try store.accountDecision(for: stored), .proceed)
        try store.claim(for: stored)
        XCTAssertEqual(try store.accountDecision(for: mine), .ask(unsent: 1, server: "a.example", ownerKnown: false))
    }

    func testAnUnknownAccountNeverReplacesAKnownOne() throws {
        let store = try makeStore()
        try queueDelete(store)
        try store.claim(for: mine)
        try store.claim(for: AccountIdentity(serverURL: "https://a.example", account: nil))
        XCTAssertEqual(try store.accountDecision(for: AccountIdentity(serverURL: "https://a.example", account: "2")),
                       .ask(unsent: 1, server: "a.example", ownerKnown: true))
    }

    func testCredentialsKeepTheAccountAndStillReadOlderBlobs() throws {
        let saved = Credentials(serverURL: "https://a.example", token: "t", authMethod: .token, account: "5")
        XCTAssertEqual(try JSONDecoder().decode(Credentials.self, from: try JSONEncoder().encode(saved)), saved)
        let older = Data(#"{"serverUrl":"https://a.example","token":"t","authMethod":"token"}"#.utf8)
        XCTAssertNil(try JSONDecoder().decode(Credentials.self, from: older).account)
    }
}
