import CriaKit
import Foundation
#if canImport(ActivityKit) && os(iOS)
import ActivityKit
#endif

/// Keeps the running timer's Live Activity (Lock Screen and Dynamic Island) in step with `TimeTracker`: one activity
/// for the running entry, ended when the timer stops. iOS only; a no-op on the Mac, whose menu bar shows the timer.
@MainActor
enum TimerLiveActivity {
    static func sync(_ entry: TimeEntry?, title: String, taskLocalId: String?) {
        #if canImport(ActivityKit) && os(iOS)
        let current = Activity<TimerActivityAttributes>.activities
        guard let entry, let start = entry.start, ActivityAuthorizationInfo().areActivitiesEnabled else {
            end(current)
            return
        }
        let content = ActivityContent(state: TimerActivityAttributes.ContentState(start: start, title: title), staleDate: nil)
        if let match = current.first(where: { $0.attributes.entryId == entry.id }) {
            end(current.filter { $0.id != match.id })
            if match.content.state != content.state {
                let matchId = match.id
                // Looked up again inside the task: an Activity is not Sendable, so it cannot be passed in.
                Task {
                    for activity in Activity<TimerActivityAttributes>.activities where activity.id == matchId {
                        await activity.update(content)
                    }
                }
            }
            return
        }
        end(current)
        let attributes = TimerActivityAttributes(entryId: entry.id, taskLocalId: taskLocalId)
        // Fails when the app is in the background or activities are off; the next foreground refresh tries again.
        _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
        #endif
    }

    #if canImport(ActivityKit) && os(iOS)
    private static func end(_ activities: [Activity<TimerActivityAttributes>]) {
        let ids = Set(activities.map(\.id))
        guard !ids.isEmpty else { return }
        Task {
            for activity in Activity<TimerActivityAttributes>.activities where ids.contains(activity.id) {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
    #endif
}
