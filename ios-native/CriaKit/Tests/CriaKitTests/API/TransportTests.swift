import XCTest
@testable import CriaKit

/// Query encoding, fallback paths, and which failures open the circuit breaker.
final class TransportTests: XCTestCase {
    func testPlusInAQueryIsEncoded() async throws {
        let transport = StubTransport { _, _ in (200, "[]", [:]) }
        let api = ApiClient(session: FakeSession(), core: HTTPCore(transport: transport))
        _ = try await api.searchUsers("c++")
        let query = try XCTUnwrap(transport.requests.first?.url?.query)
        XCTAssertTrue(query.contains("s=c%2B%2B"), query)
    }

    func testAvatarTriesTheCurrentPathThenTheOldOne() async throws {
        let transport = StubTransport { request, _ in
            request.url?.path.hasPrefix("/api/v1/avatar/") == true ? (404, "{}", [:]) : (200, "PNG", ["Content-Type": "image/png"])
        }
        let api = ApiClient(session: FakeSession(), core: HTTPCore(transport: transport))
        let data = try await api.avatarData(username: "sam")
        XCTAssertEqual(String(bytes: data, encoding: .utf8), "PNG")
        XCTAssertEqual(transport.requests.compactMap { $0.url?.path }, ["/api/v1/avatar/sam", "/api/v1/sam/avatar"])
    }

    func testServerImagePathOnlyForTheServer() throws {
        let url = try XCTUnwrap(URL(string: "https://vk.example/api/v1/tasks/3/attachments/9"))
        XCTAssertEqual(AppServices.apiPath(of: url, base: "https://vk.example"), "/tasks/3/attachments/9")
        XCTAssertNil(AppServices.apiPath(of: url, base: "https://other.example"))
    }

    func testCancelledRequestsDoNotOpenTheBreaker() async throws {
        let transport = StubTransport { _, index in
            if index <= 6 { throw CancellationError() }
            return (200, "{}", [:])
        }
        let core = HTTPCore(transport: transport)
        let request = URLRequest(url: try XCTUnwrap(URL(string: "https://vk.example/api/v1/info")))
        for _ in 0..<6 {
            do { _ = try await core.fetchOnce(request) } catch { XCTAssertTrue(error is CancellationError) }
        }
        let response = try await core.fetchOnce(request)
        XCTAssertEqual(response.status, 200)
    }
}
