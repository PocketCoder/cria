import XCTest
@testable import CriaKit

/// A reaction goes to the server at once, so a refusal must not leave it showing on this device.
final class CommentReactionServiceTests: XCTestCase {
    private func makeServices(_ server: StubServer) async throws -> (services: AppServices, comment: String) {
        let store = try makeStore()
        try seedProject(store)
        let task = try seedSyncedTask(store, serverId: 5)
        let json = #"{"id": 1, "comment": "a", "author": {"id": 9, "username": "u"}}"#
        try store.replaceTaskCommentsFromServer(taskLocalId: task, [try decodeFixture(CommentResponse.self, json)])
        server.json("GET /user", #"{"id": 5, "username": "jake"}"#)
        let blobs = FileManager.default.temporaryDirectory.appendingPathComponent("blobs-\(UUID().uuidString)")
        let services = await AppServices(api: server.api(), store: store, blobDirectory: blobs)
        return (services, try XCTUnwrap(store.comments(forTask: task).first).localId)
    }

    func testARefusedReactionIsTakenBackAndReported() async throws {
        let server = StubServer()
        let (services, comment) = try await makeServices(server)
        server.json("PUT /comments/1/reactions", #"{"message": "no"}"#, status: 403)
        do {
            try await services.toggleCommentReaction(commentLocalId: comment, emoji: "🎉")
            XCTFail("a refused reaction must throw")
        } catch {}
        XCTAssertNil(try services.store.comment(localId: comment)?.reactions?["🎉"])

        // The failure does not block the next one.
        server.json("PUT /comments/1/reactions", "{}")
        try await services.toggleCommentReaction(commentLocalId: comment, emoji: "🎉")
        XCTAssertEqual(try services.store.comment(localId: comment)?.reactions?["🎉"]?.map(\.id), [5])
    }

    func testARefusedRemovalPutsTheReactionBack() async throws {
        let server = StubServer()
        let (services, comment) = try await makeServices(server)
        server.json("PUT /comments/1/reactions", "{}")
        try await services.toggleCommentReaction(commentLocalId: comment, emoji: "🎉")
        server.json("POST /comments/1/reactions/delete", #"{"message": "no"}"#, status: 403)
        do {
            try await services.toggleCommentReaction(commentLocalId: comment, emoji: "🎉")
            XCTFail("a refused removal must throw")
        } catch {}
        XCTAssertEqual(try services.store.comment(localId: comment)?.reactions?["🎉"]?.map(\.id), [5])
    }
}
