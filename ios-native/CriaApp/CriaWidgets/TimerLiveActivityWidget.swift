#if os(iOS)
import ActivityKit
import CriaKit
import SwiftUI
import WidgetKit

/// The running timer on the Lock Screen and in the Dynamic Island: the task, a clock counted up from the entry's
/// start, and Stop. Tapping opens the task; Stop opens Cria through `cria://timer/stop`, which stops it there.
struct TimerLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            TimerLockScreenView(context: context)
                .activityBackgroundTint(WidgetTheme.background)
                .widgetURL(taskURL(context))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: "timer").foregroundStyle(WidgetTheme.accent).padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    TimerClock(start: context.state.start).font(.title3.monospacedDigit()).foregroundStyle(WidgetTheme.accent)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.state.title).font(.headline).lineLimit(1)
                        Spacer()
                        StopTimerLink()
                    }
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundStyle(WidgetTheme.accent)
            } compactTrailing: {
                TimerClock(start: context.state.start).monospacedDigit().frame(maxWidth: 56).foregroundStyle(WidgetTheme.accent)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(WidgetTheme.accent)
            }
            .widgetURL(taskURL(context))
        }
    }

    private func taskURL(_ context: ActivityViewContext<TimerActivityAttributes>) -> URL? {
        context.attributes.taskLocalId.flatMap(DeepLink.taskURL(localId:))
    }
}

/// Counts up from `start` on its own, so the activity is never updated while it runs.
private struct TimerClock: View {
    let start: Date

    var body: some View {
        Text(timerInterval: start...Date.distantFuture, countsDown: false)
            .multilineTextAlignment(.trailing)
    }
}

private struct StopTimerLink: View {
    var body: some View {
        if let url = DeepLink.stopTimerURL {
            Link(destination: url) {
                Label("Stop", systemImage: "stop.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(WidgetTheme.accent.opacity(0.16), in: Capsule())
                    .foregroundStyle(WidgetTheme.accent)
            }
        }
    }
}

private struct TimerLockScreenView: View {
    let context: ActivityViewContext<TimerActivityAttributes>

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "timer")
                .font(.title2)
                .foregroundStyle(WidgetTheme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(context.state.title).font(.headline).foregroundStyle(WidgetTheme.foreground).lineLimit(1)
                TimerClock(start: context.state.start)
                    .font(.title2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(WidgetTheme.accent)
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            StopTimerLink()
        }
        .padding(16)
    }
}
#endif
