#if canImport(ActivityKit) && os(iOS)
import ActivityKit
import Foundation

/// The running timer's Live Activity, shared by the app (which starts, updates and ends it) and the widget
/// extension (which draws it). The clock is drawn from `start`, so the activity needs no updates while it runs.
public struct TimerActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var start: Date
        public var title: String

        public init(start: Date, title: String) {
            self.start = start
            self.title = title
        }
    }

    /// The server's time entry id: a new entry is a new activity.
    public var entryId: Int
    /// The task on this device, for the tap-to-open link.
    public var taskLocalId: String?

    public init(entryId: Int, taskLocalId: String?) {
        self.entryId = entryId
        self.taskLocalId = taskLocalId
    }
}
#endif
