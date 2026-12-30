import XCTest
@testable import CriaKit

/// Preferences that follow the account.
final class SyncedPreferencesTests: XCTestCase {
    func testSyncedPreferencesApplyAndDiff() {
        var prefs = LocalPreferences.default
        prefs = SyncedPreferences.applying(["colorScheme": .string("dark"), "timeFormat": .string("12h")], to: prefs)
        XCTAssertEqual(prefs.colorScheme, .dark)
        XCTAssertEqual(prefs.timeFormat, .h12)
        var changed = prefs
        changed.colorScheme = .system
        XCTAssertEqual(SyncedPreferences.change(from: prefs, to: changed)?.cria, ["colorScheme": .string("system")])
        XCTAssertNil(SyncedPreferences.change(from: prefs, to: prefs))
    }
}
