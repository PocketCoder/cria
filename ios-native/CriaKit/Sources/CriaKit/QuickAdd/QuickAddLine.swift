import Foundation

/// The key quick add's prefix mode is stored under (Settings > Quick add), in the app's standard defaults.
public let quickAddMagicModeKey = "cria.quickAddMagicMode"

/// Parses a line typed into any add-task field the way quick add's sheet does, with this device's settings: the prefix
/// mode, date detection, the account's default due time and the expanded syntax. For fields that have no view
/// environment to read them from (Siri, a Kanban column, the Mac menu bar).
public func parseQuickAddLine(_ line: String, now: Date = Date(), defaults: UserDefaults = .standard) -> QuickAddResult {
    let custom = PreferencesStore(defaults: defaults).load().custom
    let mode = defaults.string(forKey: quickAddMagicModeKey).flatMap(QuickAddMagicMode.init(rawValue:)) ?? .default
    return parseQuickAddTask(
        line,
        options: QuickAddOptions(
            now: now, mode: mode, detectDates: custom.detectDates,
            defaultDueTime: QuickAddDefaults.current(in: defaults).dueTime, expanded: custom.expandedQuickAdd
        )
    )
}

extension CriaStore {
    /// Creates a task from a parsed line: its title, dates, priority, repeat, labels, assignees and reminders. It goes
    /// in `projectLocalId` unless a typed `+project` names another one; `dueDate` is used when the line gives none.
    @discardableResult
    public func createTask(parsed: QuickAddResult, projectLocalId: String, dueDate: String? = nil) throws -> TaskRecord {
        let title = parsed.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { throw ValidationError(message: "A task needs a title.") }
        let fields = QuickAddFields(
            dueDate: parsed.dueDate ?? dueDate, priority: parsed.priority ?? 0, repeatAfter: parsed.repeatAfter,
            repeatMode: parsed.repeatMode, startDate: parsed.startDate, endDate: parsed.endDate
        )
        guard let input = buildQuickAddInput(
            title: title, projectTitle: parsed.projectTitle, projects: try projects(),
            selectedProjectId: projectLocalId, fallbackProjectId: projectLocalId, fields: fields
        ) else { throw CriaStoreError.notFound(projectLocalId) }
        return try persistQuickAdd(
            input, labelTitles: parsed.labelTitles, assigneeUsernames: parsed.assigneeUsernames, reminders: parsed.reminders
        )
    }
}
