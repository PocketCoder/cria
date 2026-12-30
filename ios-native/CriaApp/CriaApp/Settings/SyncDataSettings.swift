import CriaKit
import SwiftUI

/// Settings > Sync and data: the server and the queue, which API to use, cached images, and this account's data.
struct SyncDataSections: View {
    let services: AppServices
    let model: SettingsModel
    let sync: SyncOverview
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    @State private var refreshing = false
    /// Talk to the server's v1 API even when it offers v2 (read by `VersionResolver`).
    @AppStorage(ApiVersionPolicy.forceV1Key) private var forceV1 = false
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false

    var body: some View {
        Section {
            LabeledContent("Server", value: sync.status.errors.isEmpty ? "Connected" : "Can\u{2019}t reach")
            SettingsLinkRow("Waiting to sync", value: "\(sync.waiting)") { OutboxView(services: services) }
            #if os(macOS)
            Button(sync.status.isSyncing ? "Syncing\u{2026}" : "Sync now") { Task { await services.coordinator.forceSync() } }
                .disabled(sync.status.isSyncing)
            #endif
            Button(refreshing ? "Fetching\u{2026}" : "Fetch everything again") { fetchAll() }
                .disabled(refreshing || sync.status.isSyncing)
            Picker("Server API", selection: $forceV1) {
                Text("Automatic").tag(false)
                Text("v1").tag(true)
            }
        } footer: {
            Text("Changes that have not synced yet are kept.")
        }
        Section("Storage") {
            LabeledContent("Cached backgrounds", value: "\(model.backgroundCount)")
            Button("Clear cached backgrounds") { model.clearBackgrounds() }
                .disabled(model.backgroundCount == 0)
        }
        Section("Your data") {
            if !isLinkShare {
                SettingsLinkRow("Export") { ExportSettingsView(services: services) }
                SettingsLinkRow("Delete account", isDestructive: true) { DeleteAccountView(services: services) }
            }
            WipeDeviceButton(services: services, onSignOut: onSignOut)
        }
    }

    private func fetchAll() {
        refreshing = true
        Task {
            await services.fullRefresh()
            refreshing = false
        }
    }
}

/// The sync state behind the first screen's "Up to date" and the Sync and data screen, followed while Settings is open.
@MainActor @Observable
final class SyncOverview {
    private(set) var status = SyncStatus()
    private(set) var waiting = 0
    private(set) var failed = 0

    var summary: String {
        if failed > 0 { return "\(failed) failed" }
        if !status.errors.isEmpty { return "Can\u{2019}t reach" }
        return waiting == 0 ? "Up to date" : "\(waiting) waiting"
    }

    func followStatus(_ services: AppServices) async {
        for await next in services.coordinator.status.subscribe() { status = next }
    }

    func followQueue(_ services: AppServices) async {
        let changes = observeStore(services.store, kinds: [.outbox]) { reading in
            OutboxCounts(waiting: try reading.outboxCount(), failed: try reading.deadLetters().count)
        }
        for await next in changes {
            waiting = next.waiting
            failed = next.failed
        }
    }
}

private struct OutboxCounts: Sendable {
    let waiting: Int
    let failed: Int
}

/// Signs out and deletes this device's copy (database, queued uploads and cached backgrounds, which the widget and share
/// extension also read). It asks first and says how many changes have not reached the server, since those go with it.
struct WipeDeviceButton: View {
    let services: AppServices
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    @State private var prompt: Prompt?

    #if os(macOS)
    private static let device = "Mac"
    #else
    private static let device = "iPhone"
    #endif

    /// Counts read when the button is tapped. Nil when the queue could not be read.
    private struct Prompt {
        let pending: Int?
        let failed: Int?
    }

    var body: some View {
        Button("Sign out and delete data on this \(Self.device)", role: .destructive) { ask() }
            .alert("Delete data on this \(Self.device)?", isPresented: isAsking, presenting: prompt) { _ in
                Button("Sign Out and Delete", role: .destructive) { onSignOut(true) }
                Button("Cancel", role: .cancel) {}
            } message: { prompt in
                Text(Self.message(for: prompt))
            }
    }

    /// Built outside the view builder (see `NewTasksSections`).
    private var isAsking: Binding<Bool> {
        Binding(get: { prompt != nil }, set: { if !$0 { prompt = nil } })
    }

    private func ask() {
        let store = services.store
        prompt = Prompt(pending: try? store.outboxCount(), failed: try? store.deadLetters().count)
    }

    private static func message(for prompt: Prompt) -> String {
        var parts: [String] = []
        switch prompt.pending {
        case .none:
            parts.append("Changes that have not reached the server yet will be lost.")
        case .some(0):
            parts.append("Every change on this \(device) has reached the server.")
        case .some(let count):
            parts.append("\(changes(count)) on this \(device) \(count == 1 ? "has" : "have") not reached the server yet and will be lost.")
        }
        if let failed = prompt.failed, failed > 0 {
            parts.append("\(changes(failed)) that failed to sync will also be lost.")
        }
        parts.append("Your tasks on the server are not affected.")
        return parts.joined(separator: " ")
    }

    private static func changes(_ count: Int) -> String {
        count == 1 ? "1 change" : "\(count) changes"
    }
}
