import Foundation
import GRDB

/// One block of tracked time (Vikunja's pro `time_tracking` feature, API v2 from 2.4.0). A running timer has no end.
public struct TimeEntry: Decodable, Equatable, Sendable, Identifiable {
    public struct User: Decodable, Equatable, Sendable {
        public let id: Int
        public let username: String?
        public let name: String?
    }

    public let id: Int
    /// 0 or nil when the entry is not on a task.
    public let taskId: Int?
    public let projectId: Int?
    public let startTime: String
    /// Nil while the timer runs.
    public let endTime: String?
    public let comment: String?
    public let user: User?
    /// The task's title, when the server sent the task with the entry.
    public let taskTitle: String?

    enum CodingKeys: String, CodingKey {
        case id, comment, user, task
        case taskId = "task_id"
        case projectId = "project_id"
        case startTime = "start_time"
        case endTime = "end_time"
    }

    private struct TaskStub: Decodable {
        let title: String?
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        taskId = try container.decodeIfPresent(Int.self, forKey: .taskId)
        projectId = try container.decodeIfPresent(Int.self, forKey: .projectId)
        startTime = try container.decode(String.self, forKey: .startTime)
        endTime = normaliseDate(try container.decodeIfPresent(String.self, forKey: .endTime))
        comment = try container.decodeIfPresent(String.self, forKey: .comment)
        user = try? container.decodeIfPresent(User.self, forKey: .user)
        taskTitle = (try? container.decodeIfPresent(TaskStub.self, forKey: .task))??.title
    }

    public init(id: Int, taskId: Int?, startTime: String, endTime: String?, comment: String? = nil,
                user: User? = nil, taskTitle: String? = nil) {
        self.id = id
        self.taskId = taskId
        self.projectId = nil
        self.startTime = startTime
        self.endTime = endTime
        self.comment = comment
        self.user = user
        self.taskTitle = taskTitle
    }

    public var isRunning: Bool { endTime == nil }

    public var start: Date? { DueDates.parse(startTime) }

    /// How long the entry ran, up to `now` for a running one.
    public func duration(now: Date = Date()) -> TimeInterval {
        guard let start else { return 0 }
        let end = endTime.flatMap(DueDates.parse) ?? now
        return max(0, end.timeIntervalSince(start))
    }
}

/// Sums and labels for time entries.
public enum TimeTotals {
    public static func total(_ entries: [TimeEntry], now: Date = Date()) -> TimeInterval {
        entries.reduce(0) { $0 + $1.duration(now: now) }
    }

    /// The part of each entry that falls on `now`'s day (an entry over midnight counts only today's share).
    public static func today(_ entries: [TimeEntry], now: Date = Date(), calendar: Calendar = .cria) -> TimeInterval {
        let dayStart = calendar.startOfDay(for: now)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return 0 }
        return entries.reduce(0) { sum, entry in
            guard let start = entry.start else { return sum }
            let end = entry.endTime.flatMap(DueDates.parse) ?? now
            let overlap = min(end, dayEnd).timeIntervalSince(max(start, dayStart))
            return sum + max(0, overlap)
        }
    }

    /// "1h 05m", "12m", "0m": totals.
    public static func short(_ interval: TimeInterval) -> String {
        let minutes = Int(interval / 60)
        let hours = minutes / 60
        return hours > 0 ? String(format: "%dh %02dm", hours, minutes % 60) : "\(minutes)m"
    }

    /// "0:42:10", "1:05:00": a running timer.
    public static func clock(_ interval: TimeInterval) -> String {
        let seconds = max(0, Int(interval))
        return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }
}

/// The body of a new entry: a running timer is one with no end.
private struct NewTimeEntry: Encodable, Sendable {
    let taskId: Int
    let startTime: String

    enum CodingKeys: String, CodingKey {
        case taskId = "task_id"
        case startTime = "start_time"
    }
}

public extension ApiClient {
    /// Whether this server tracks time: API v2 and the licence's `time_tracking` feature.
    func supportsTimeTracking() async -> Bool {
        guard await currentVersion() == .apiV2, let info = try? await info() else { return false }
        return info.proFeatures.contains("time_tracking")
    }

    /// Every entry on a task, oldest first as the server sends them.
    func timeEntries(taskServerId: Int) async throws -> [TimeEntry] {
        let raws = try await fetchAllPages("/tasks/\(taskServerId)/time-entries")
        return raws.compactMap { try? JSONDecoder().decode(TimeEntry.self, from: $0) }
    }

    /// The signed-in user's running timer, if any. The filter matches every running entry the user can see, so
    /// other people's are dropped by `userId`.
    func runningTimer(userId: Int?) async throws -> TimeEntry? {
        let rows: [TimeEntry] = try await get("/time-entries", query: ["filter": "end_time = null", "per_page": "50"])
        return rows.first { $0.isRunning && (userId == nil || $0.user?.id == userId) }
    }

    /// Starts a timer on a task now. The server stops the user's running timer first.
    @discardableResult
    func startTimer(taskServerId: Int, at start: Date = Date()) async throws -> TimeEntry {
        let body = NewTimeEntry(taskId: taskServerId, startTime: ISO8601DateFormatter().string(from: start))
        return try await send(.post, "/time-entries", body: body).decoded()
    }

    /// Stops the running timer. Nil when none was running (the server answers 404).
    @discardableResult
    func stopTimer() async throws -> TimeEntry? {
        let response = try await send(.post, "/time-entries/timer/stop")
        if response.status == 404 { return nil }
        return try response.decoded()
    }

    func deleteTimeEntry(id: Int) async throws {
        try await perform(.delete, "/time-entries/\(id)")
    }
}

extension CriaStore {
    /// The local id of a stored task, for opening a timer's task. Nil when it is not on this device.
    public func taskLocalId(serverId: Int) throws -> String? {
        try database.writer.read { connection in
            try String.fetchOne(
                connection, sql: "SELECT local_id FROM tasks WHERE server_id = ? AND deleted = 0 LIMIT 1", arguments: [serverId]
            )
        }
    }
}
