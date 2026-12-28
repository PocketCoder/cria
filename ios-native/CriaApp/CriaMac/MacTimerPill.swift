import CriaKit
import SwiftUI

/// The running timer in the window's toolbar: the task, the clock and stop. Click the title to open the task.
struct MacTimerPill: View {
    let services: AppServices
    var onOpen: (String) -> Void
    private var tracker: TimeTracker { TimeTracker.shared }

    var body: some View {
        if let entry = tracker.running {
            HStack(spacing: 6) {
                Circle().fill(Color(.primary)).frame(width: 7, height: 7)
                Button {
                    if let id = tracker.runningTaskLocalId { onOpen(id) }
                } label: {
                    Text(tracker.runningTitle(services)).font(.system(size: 12)).lineLimit(1).frame(maxWidth: 160)
                }
                .buttonStyle(.plain)
                RunningClock(entry: entry).font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(Color(.primary))
                Button { Task { await tracker.stop(services) } } label: {
                    Image(systemName: "stop.fill").font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .help("Stop Timer")
                .accessibilityLabel("Stop timer")
            }
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Color(.primary).opacity(0.1), in: Capsule())
        }
    }
}

/// The menu bar icon: the running timer's minutes beside the mark while one runs.
struct MacMenuBarLabel: View {
    private var tracker: TimeTracker { TimeTracker.shared }

    var body: some View {
        if let entry = tracker.running {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                Label(TimeTotals.short(entry.duration(now: context.date)), systemImage: "timer")
                    .labelStyle(.titleAndIcon)
            }
        } else {
            Image(systemName: "checkmark.circle")
        }
    }
}
