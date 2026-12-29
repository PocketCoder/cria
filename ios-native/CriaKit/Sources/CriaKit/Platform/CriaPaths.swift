import Foundation

/// Where the app, the share extension, the widget and App Intents find the one database. It lives in the App Group
/// container from the start (S-00 decision), so no process needs a migration to see it.
public enum CriaPaths {
    /// The group as named in the entitlements files. SideStore signs with it renamed: see `sharedGroup`.
    public static let appGroup = "group.io.cria.app"
    public static let databaseName = "cria.sqlite"

    /// The App Group container when the build is signed with the group, else Application Support.
    public static func dataDirectory(fileManager: FileManager = .default) -> URL {
        #if os(macOS)
        // No app group on macOS (self-signed builds cannot get one). The Tauri app's files sit in the parent folder,
        // so `Native` keeps clear of them. The widget extension finds the same folder (`macDataDirectory`).
        if let url = macDataDirectory(fileManager: fileManager) { return url }
        #endif
        if let group = fileManager.containerURL(forSecurityApplicationGroupIdentifier: sharedGroup) {
            return group
        }
        return privateDirectory(fileManager: fileManager)
    }

    private static func privateDirectory(fileManager: FileManager) -> URL {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        return (support ?? fileManager.temporaryDirectory).appendingPathComponent("Cria", isDirectory: true)
    }

    #if os(macOS)
    private static func macDataDirectory(fileManager: FileManager) -> URL? {
        let support: URL
        if isAppExtension {
            // The widget extension is sandboxed: its Application Support is inside its own container. It reads the
            // app's folder through a temporary-exception entitlement (CriaWidgetsMac.entitlements), at the real path.
            guard let home = realHomeDirectory() else { return nil }
            support = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        } else {
            guard let url = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
            support = url
        }
        let url = support
            .appendingPathComponent(hostBundleIdentifier, isDirectory: true)
            .appendingPathComponent("Native", isDirectory: true)
        try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static var isAppExtension: Bool { Bundle.main.bundleURL.pathExtension == "appex" }

    /// The app's bundle id, also from inside its extension ("io.cria.app.nightly.widgets" -> "io.cria.app.nightly"),
    /// so the widget finds the database of the app flavour it shipped in.
    static var hostBundleIdentifier: String {
        let identifier = Bundle.main.bundleIdentifier ?? "io.cria.app.dev"
        guard isAppExtension, let dot = identifier.lastIndex(of: ".") else { return identifier }
        return String(identifier[..<dot])
    }

    /// The user's home folder, not the sandbox container `NSHomeDirectory()` gives a sandboxed process.
    private static func realHomeDirectory() -> URL? {
        guard let entry = getpwuid(getuid()), let directory = entry.pointee.pw_dir else { return nil }
        return URL(fileURLWithPath: String(cString: directory), isDirectory: true)
    }
    #endif

    public static func databaseURL(root: URL = dataDirectory()) -> URL {
        root.appendingPathComponent(databaseName)
    }

    public static func blobDirectory(root: URL = dataDirectory()) -> URL {
        root.appendingPathComponent("blobs", isDirectory: true)
    }

    /// Defaults shared between the app and its extensions. On macOS there is no group, so this is a plain preferences
    /// domain, which the sandboxed widget reads through a shared-preference exception.
    public static func sharedDefaults() -> UserDefaults {
        UserDefaults(suiteName: sharedGroup) ?? .standard
    }

    /// Opens the shared database for an extension or intent. It never migrates: only the app owns the schema.
    /// Nor does it create the file: the app would take an empty one for its data.
    public static func openDatabase(root: URL = dataDirectory(), readOnly: Bool = false) throws -> CriaDatabase {
        let url = databaseURL(root: root)
        guard FileManager.default.fileExists(atPath: url.path) else { throw DatabaseMissingError() }
        return try CriaDatabase.open(at: url, migrate: false, readOnly: readOnly)
    }
}

/// The app has not made its database yet, or this process cannot reach it.
public struct DatabaseMissingError: Error, Equatable, CustomStringConvertible {
    public var description: String { "Open Cria once to load your tasks, then try again." }
}

// MARK: The App Group of a sideloaded app

extension CriaPaths {
    /// The group this build was signed with. An Apple ID can only sign with groups of its own, so SideStore adds the team
    /// to the name ("group.io.cria.app.ABCDE12345"). The profile it puts in the app and in each extension says which.
    static let sharedGroup: String = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let profile = try? Data(contentsOf: url) else { return appGroup }
        return signedGroup(inProfile: profile) ?? appGroup
    }()

    /// Cria's group in a provisioning profile: a signed message with an XML property list inside.
    static func signedGroup(inProfile profile: Data) -> String? {
        guard let start = profile.range(of: Data("<?xml".utf8)),
              let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                from: profile.subdata(in: start.lowerBound..<end.upperBound), format: nil
              ) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String] else { return nil }
        return groups.first { $0 == appGroup } ?? groups.first { $0.hasPrefix(appGroup + ".") }
    }

    /// Up to 0.17.1 the .ipa was built without its App Group, so the app kept its data in a folder of its own, where the
    /// widget and the share extension could not see it. Moves that data, unsent changes included, into the group. Only
    /// the app calls this, before it opens the database.
    public static func moveDataIntoGroup(fileManager: FileManager = .default) throws {
        #if !os(macOS)
        let shared = dataDirectory(fileManager: fileManager)
        let old = privateDirectory(fileManager: fileManager)
        if shared != old { try moveData(from: old, to: shared, fileManager: fileManager) }
        #endif
    }

    /// Copies the database last, so its presence means the copy is complete: one cut short starts again next time, and
    /// the originals go only once everything has arrived. A database already at `new` is never replaced.
    static func moveData(from old: URL, to new: URL, fileManager: FileManager = .default) throws {
        guard fileManager.fileExists(atPath: databaseURL(root: old).path),
              !fileManager.fileExists(atPath: databaseURL(root: new).path) else { return }
        // Without the -shm file: SQLite rebuilds it from the WAL.
        for name in ["blobs", "\(databaseName)-wal", databaseName] {
            let source = old.appendingPathComponent(name), target = new.appendingPathComponent(name)
            if fileManager.fileExists(atPath: target.path) { try fileManager.removeItem(at: target) }
            guard fileManager.fileExists(atPath: source.path) else { continue }
            // Under another name first, so a half-copied database never has the real one.
            let partial = new.appendingPathComponent("\(name).partial")
            try? fileManager.removeItem(at: partial)
            try fileManager.copyItem(at: source, to: partial)
            try fileManager.moveItem(at: partial, to: target)
        }
        try? LocalDataWipe.wipe(root: old, fileManager: fileManager)
    }
}
