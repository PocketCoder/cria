import XCTest
@testable import CriaKit

/// A failed check is not remembered as "not supported".
final class TimeTrackingCheckTests: XCTestCase {
    func testTimeTrackingCheckThrowsWhenTheServerFails() async throws {
        let server = StubServer()
        server.json("GET /info", "{}", status: 503)
        let api = server.api(version: .apiV2)
        do {
            _ = try await api.checkTimeTracking()
            XCTFail("a failed check must throw")
        } catch {}
        server.json("GET /info", #"{"version": "v2.7.0", "enabled_pro_features": ["time_tracking"]}"#)
        let supported = try await api.checkTimeTracking()
        XCTAssertTrue(supported)
    }
}
