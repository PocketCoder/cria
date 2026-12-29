import Foundation

/// What quick add holds but has not added: kept on this device, so quitting or closing it does not lose the text.
/// Dates and pickers are as the sheet has them ("" for none).
public struct QuickAddDraft: Codable, Equatable, Sendable {
    public static let defaultsKey = "cria.quickAddDraft"

    public var line = ""
    public var note = ""
    public var subtasks: [String] = []
    public var subtaskLine = ""
    public var dueISO = ""
    /// The start date. Named as stored, so a draft kept by an earlier version still reads.
    public var whenISO = ""
    public var priority = 0
    public var labelTitles: [String] = []
    public var reminders: [QuickAddReminder] = []
    /// The project, when it was picked by hand.
    public var pickedProjectId: String?
    /// Tasks waiting in the list, in multiple mode.
    public var queue: [QuickAddBatchItem] = []

    public init() {}

    /// Only what was written counts: a date or project alone is not worth bringing back.
    public var isEmpty: Bool {
        queue.isEmpty && ([line, note, subtaskLine] + subtasks).allSatisfy {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    /// Nil when nothing is stored, or it cannot be read (written by another version).
    public static func load(from defaults: UserDefaults = .standard) -> QuickAddDraft? {
        guard let data = defaults.data(forKey: defaultsKey),
              let draft = try? JSONDecoder().decode(QuickAddDraft.self, from: data), !draft.isEmpty else { return nil }
        return draft
    }

    /// Replaces the stored draft; an empty one clears it.
    public func save(to defaults: UserDefaults = .standard) {
        guard !isEmpty, let data = try? JSONEncoder().encode(self) else { return Self.clear(in: defaults) }
        defaults.set(data, forKey: Self.defaultsKey)
    }

    public static func clear(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: defaultsKey)
    }
}
