import Foundation

/// A time entry being added by hand or edited. v2's `PUT /time-entries/{id}` replaces the whole entry, so the body
/// always carries the task, both times and the comment.
public struct TimeEntryDraft: Equatable, Sendable {
    public var taskId: Int
    public var start: Date
    /// Nil keeps a running timer running.
    public var end: Date?
    public var comment: String

    public init(taskId: Int, start: Date, end: Date?, comment: String = "") {
        self.taskId = taskId
        self.start = start
        self.end = end
        self.comment = comment
    }

    /// The draft for an existing entry.
    public init?(editing entry: TimeEntry, taskId: Int) {
        guard let start = entry.start else { return nil }
        self.init(taskId: entry.taskId ?? taskId, start: start, end: entry.endTime.flatMap(DueDates.parse),
                  comment: entry.comment ?? "")
    }

    /// A new entry ending now (to the minute) and lasting `minutes`.
    public static func ending(now: Date = Date(), minutes: Int = 30, taskId: Int, calendar: Calendar = .cria) -> TimeEntryDraft {
        let end = calendar.dateInterval(of: .minute, for: now)?.start ?? now
        let start = calendar.date(byAdding: .minute, value: -minutes, to: end) ?? end
        return TimeEntryDraft(taskId: taskId, start: start, end: end)
    }

    /// Why the draft cannot be saved, or nil.
    public func problem(now: Date = Date()) -> String? {
        if start > now { return "The start can't be in the future." }
        if let end {
            if end <= start { return "The end must be after the start." }
            if end > now.addingTimeInterval(60) { return "The end can't be in the future." }
        }
        return nil
    }

    var body: TimeEntryBody {
        let formatter = ISO8601DateFormatter()
        let note = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        return TimeEntryBody(taskId: taskId, startTime: formatter.string(from: start), endTime: end.map(formatter.string(from:)),
                             comment: note)
    }
}

/// The JSON for a time entry write.
struct TimeEntryBody: Encodable, Sendable {
    let taskId: Int
    let startTime: String
    let endTime: String?
    let comment: String

    enum CodingKeys: String, CodingKey {
        case taskId = "task_id"
        case startTime = "start_time"
        case endTime = "end_time"
        case comment
    }
}

public extension ApiClient {
    /// Adds a finished entry by hand.
    @discardableResult
    func createTimeEntry(_ draft: TimeEntryDraft) async throws -> TimeEntry {
        try await send(.post, "/time-entries", body: draft.body).decoded()
    }

    /// Replaces an entry's task, times and comment.
    @discardableResult
    func updateTimeEntry(id: Int, _ draft: TimeEntryDraft) async throws -> TimeEntry {
        try await send(.put, "/time-entries/\(id)", body: draft.body).decoded()
    }
}
