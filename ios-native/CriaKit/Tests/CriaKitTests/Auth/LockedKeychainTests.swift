import XCTest
@testable import CriaKit

private struct LockedSlot: SecretSlot {
    func read() throws -> String? { throw NetworkError("locked") }
    func write(_ value: String) throws {}
    func delete() throws {}
}

/// A Keychain that cannot be read yet is not a sign-out.
final class LockedKeychainTests: XCTestCase {
    func testLockedKeychainIsNotSignedOut() async {
        let store = CredentialStore(slot: LockedSlot())
        guard case .unavailable = store.loadResult() else { return XCTFail("expected unavailable") }
        let session = AuthSession(store: store)
        await session.hydrate()
        let unavailable = await session.credentialsUnavailable
        XCTAssertTrue(unavailable)
    }
}
