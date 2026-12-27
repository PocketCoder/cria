import Foundation

/// Half-typed comments by task (local id), kept on this device until they are sent or emptied.
public enum CommentDraftStore {
    public static let defaultsKey = "cria.commentDrafts"

    public static func load(from defaults: UserDefaults = .standard) -> [String: String] {
        defaults.dictionary(forKey: defaultsKey) as? [String: String] ?? [:]
    }

    public static func save(_ drafts: [String: String], to defaults: UserDefaults = .standard) {
        if drafts.isEmpty { defaults.removeObject(forKey: defaultsKey) } else { defaults.set(drafts, forKey: defaultsKey) }
    }
}
