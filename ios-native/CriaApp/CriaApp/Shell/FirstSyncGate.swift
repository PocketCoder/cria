import CriaKit
import SwiftUI

/// Whether the lists may trust an empty result. Right after sign-in the database is empty because nothing has been
/// fetched yet, not because there is nothing to do, so the empty states ("Nothing left today", "Nothing here") wait
/// for the first task pull. One per shell, shared through the environment; a screen without one treats it as ready.
@MainActor @Observable
final class FirstSyncGate {
    enum State: Equatable {
        case waiting
        case failed(String)
        case ready
    }

    private(set) var state: State = .waiting

    var isReady: Bool { state == .ready }

    /// Follows the sync status until the first task pull has landed: tasks stored on this device (from this session or
    /// an earlier one), or a cycle that finished cleanly (an account with no tasks stores nothing). A cycle that finished
    /// with errors before any task arrived is reported, so the screen can say so instead of claiming it is empty.
    func run(_ services: AppServices) async {
        var settled: Date?
        for await status in services.coordinator.status.subscribe() {
            if (try? services.store.hasPulledTasks()) == true {
                state = .ready
                return
            }
            if status.isSyncing {
                if case .failed = state { state = .waiting }
                continue
            }
            // A finished cycle stamps `lastSyncAt`; only then are its errors complete (as in SyncBanner).
            guard let finished = status.lastSyncAt, finished != settled else { continue }
            settled = finished
            if status.errors.isEmpty {
                state = .ready
                return
            }
            state = .failed(status.errors.map(\.message).first ?? "")
        }
    }
}

/// Shown where an empty state would be while the first pull is outstanding: a quiet loading row, or the failure with a
/// way to try again.
struct FirstSyncNotice: View {
    let gate: FirstSyncGate
    let services: AppServices
    @State private var retrying = false

    var body: some View {
        switch gate.state {
        case .ready:
            EmptyView()
        case .waiting:
            HStack(spacing: 10) {
                ProgressView()
                Text("Fetching your tasks\u{2026}")
                    .font(Theme.rowSubtitle)
                    .foregroundStyle(Color(.mutedForeground))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .accessibilityElement(children: .combine)
        case .failed(let message):
            VStack(spacing: 8) {
                Text("Couldn\u{2019}t fetch your tasks")
                    .font(Theme.headline)
                    .foregroundStyle(Color(.foreground))
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .font(Theme.rowSubtitle)
                    .foregroundStyle(Color(.mutedForeground))
                    .multilineTextAlignment(.center)
                Button("Try again") {
                    retrying = true
                    Task {
                        await services.refresh()
                        retrying = false
                    }
                }
                .buttonStyle(.bordered)
                .disabled(retrying)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
    }
}
