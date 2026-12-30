import CriaKit
import Observation
import SwiftUI

/// The unread count behind the bell, kept fresh while the app is active. One per window, shared through the
/// environment, so the bells on several screens do not each poll.
@MainActor @Observable
final class NotificationInbox {
    private(set) var unread = 0

    /// Takes the count from a list the inbox screen has just read or changed.
    func apply(_ items: [AppNotification]) {
        // The poll runs every interval; an unchanged count must not redraw the toolbar that holds the bell.
        let count = items.unreadCount
        if count != unread { unread = count }
    }

    /// A failed read (offline, signed out) keeps the last count.
    func refresh(_ services: AppServices) async {
        guard let items = try? await services.api.notifications() else { return }
        apply(items)
        // New comments show as unread dots now, not at the next task pull.
        _ = try? services.store.applyUnread(from: items)
    }

    /// Reads now, then every `NotificationPolling.interval`, until the calling task is cancelled.
    func poll(_ services: AppServices) async {
        while !Task.isCancelled {
            await refresh(services)
            try? await Task.sleep(for: NotificationPolling.interval)
        }
    }
}

/// A bell with the unread count beside it. Opens the activity inbox in a sheet. A share link has no account, so no bell.
struct NotificationBell: View {
    let services: AppServices
    @Environment(NotificationInbox.self) private var inbox: NotificationInbox?
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false
    @State private var showing = false

    private var unread: Int { inbox?.unread ?? 0 }

    private func refreshInbox() {
        Task { await inbox?.refresh(services) }
    }

    var body: some View {
        if !isLinkShare {
            Button { showing = true } label: {
                // The count sits beside the bell: hung off its corner, a glass toolbar capsule could clip it.
                HStack(spacing: 3) {
                    Image(systemName: unread > 0 ? "bell.fill" : "bell")
                    if unread > 0 {
                        Text(unread > 99 ? "99+" : "\(unread)").font(Theme.footnote.weight(.semibold)).monospacedDigit()
                    }
                }
            }
            .help("Notifications")
            .accessibilityLabel(unread > 0 ? "Notifications, \(unread) unread" : "Notifications")
            .sheet(isPresented: $showing, onDismiss: refreshInbox) {
                NavigationStack {
                    NotificationsView(services: services, onClose: { showing = false })
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) { Button("Done") { showing = false } }
                        }
                }
                .macSheetFrame()
            }
        }
    }
}
