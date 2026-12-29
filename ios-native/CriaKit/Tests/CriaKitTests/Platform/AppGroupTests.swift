import XCTest
@testable import CriaKit

/// Sideloading renames the App Group, so the name comes from the provisioning profile (`CriaPaths.signedGroup`), and
/// data saved before the app could reach the group is moved into it.
final class AppGroupTests: XCTestCase {
    /// A profile as it is on disk: the plist sits between bytes that are not text.
    private func profile(groups: [String]?) throws -> Data {
        var entitlements: [String: Any] = ["application-identifier": "ABCDE12345.io.cria.app.swift"]
        entitlements["com.apple.security.application-groups"] = groups
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["Name": "Test", "Entitlements": entitlements], format: .xml, options: 0
        )
        return Data([0x30, 0x82, 0xFF, 0x00]) + plist + Data([0x00, 0xA0, 0xFE])
    }

    func testFindsTheGroupTheAppWasSignedWith() throws {
        let renamed = try profile(groups: ["group.other", "group.io.cria.app.ABCDE12345"])
        XCTAssertEqual(CriaPaths.signedGroup(inProfile: renamed), "group.io.cria.app.ABCDE12345")
        let both = try profile(groups: ["group.io.cria.app.ABCDE12345", "group.io.cria.app"])
        XCTAssertEqual(CriaPaths.signedGroup(inProfile: both), "group.io.cria.app")
    }

    func testNoGroupInTheProfile() throws {
        XCTAssertNil(CriaPaths.signedGroup(inProfile: try profile(groups: nil)))
        XCTAssertNil(CriaPaths.signedGroup(inProfile: try profile(groups: ["group.io.cria.application"])))
        XCTAssertNil(CriaPaths.signedGroup(inProfile: Data("not a profile".utf8)))
    }

    private func makeFolders() throws -> (old: URL, new: URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("group-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        let old = root.appendingPathComponent("old"), new = root.appendingPathComponent("new")
        try FileManager.default.createDirectory(at: old, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: new, withIntermediateDirectories: true)
        return (old, new)
    }

    func testMovesUnsentChangesAndQueuedFiles() throws {
        let (old, new) = try makeFolders()
        // Left open, so the latest writes are still in the WAL file, as after the app was killed.
        let database = try CriaDatabase.open(at: CriaPaths.databaseURL(root: old))
        let store = CriaStore(database: database)
        let project = try seedProject(store)
        try FileBlobStore(directory: CriaPaths.blobDirectory(root: old)).write("queued", Data("bytes".utf8))
        // Half of an earlier attempt that was cut short.
        try Data("partial".utf8).write(to: new.appendingPathComponent("cria.sqlite-wal"))

        try CriaPaths.moveData(from: old, to: new)

        let moved = CriaStore(database: try CriaDatabase.open(at: CriaPaths.databaseURL(root: new)))
        XCTAssertEqual(try moved.projects().map(\.localId), [project])
        XCTAssertEqual(try FileBlobStore(directory: CriaPaths.blobDirectory(root: new)).read("queued"), Data("bytes".utf8))
        XCTAssertFalse(FileManager.default.fileExists(atPath: CriaPaths.databaseURL(root: old).path))
        withExtendedLifetime(database) {}
    }

    func testNeverReplacesDataAlreadyInTheGroup() throws {
        let (old, new) = try makeFolders()
        try Data("old".utf8).write(to: CriaPaths.databaseURL(root: old))
        try Data("new".utf8).write(to: CriaPaths.databaseURL(root: new))
        try CriaPaths.moveData(from: old, to: new)
        XCTAssertEqual(try Data(contentsOf: CriaPaths.databaseURL(root: new)), Data("new".utf8))
        XCTAssertEqual(try Data(contentsOf: CriaPaths.databaseURL(root: old)), Data("old".utf8))
    }

    func testNothingToMove() throws {
        let (old, new) = try makeFolders()
        XCTAssertNoThrow(try CriaPaths.moveData(from: old, to: new))
        XCTAssertFalse(FileManager.default.fileExists(atPath: CriaPaths.databaseURL(root: new).path))
    }

    /// An extension must not leave an empty file behind: the app would take it for its data.
    func testExtensionsDoNotCreateTheDatabase() throws {
        let (_, new) = try makeFolders()
        XCTAssertThrowsError(try CriaPaths.openDatabase(root: new)) { XCTAssertTrue($0 is DatabaseMissingError) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: CriaPaths.databaseURL(root: new).path))
    }
}
