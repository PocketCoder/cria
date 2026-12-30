import CriaKit
import SwiftUI

/// The people assigned to a task. Remove (swipe or context menu) and assign write through the store, which queues the
/// server calls. The user search is presented by TaskDetailView through `state`.
struct AssigneesSection: View {
    let services: AppServices
    let taskLocalId: String
    let assignees: [AssigneeRecord]
    let state: TaskDetailPresentation
    /// A share link cannot search for people, so it cannot add assignees.
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false

    var body: some View {
        Section("Assignees") {
            ForEach(assignees) { assignee in
                AssigneeRow(name: Self.name(assignee), detail: Self.handle(assignee))
                    .swipeActions {
                        Button("Remove", systemImage: "person.badge.minus", role: .destructive) { remove(assignee) }
                    }
                    .contextMenu {
                        Button("Remove", systemImage: "person.badge.minus", role: .destructive) { remove(assignee) }
                    }
                    .accessibilityAction(named: "Remove") { remove(assignee) }
            }
            if !isLinkShare {
                Button("Assign…", systemImage: "person.badge.plus") { state.assigning = true }
            }
        }
    }

    /// The display name when the server has sent one, else the username.
    static func name(_ assignee: AssigneeRecord) -> String {
        if let display = assignee.displayName, !display.isEmpty { return display }
        return assignee.username ?? "User \(assignee.userId)"
    }

    /// "@username" under a display name; nothing when the name already is the username.
    static func handle(_ assignee: AssigneeRecord) -> String? {
        guard let display = assignee.displayName, !display.isEmpty, let username = assignee.username,
              display != username else { return nil }
        return "@\(username)"
    }

    private func remove(_ assignee: AssigneeRecord) {
        state.attempt { try services.store.removeAssignee(taskLocalId: taskLocalId, userId: assignee.userId) }
    }
}

/// A name with its initials in a circle, as the comment thread shows authors.
struct AssigneeRow: View {
    let name: String
    var detail: String?
    @ScaledMetric(relativeTo: .caption) private var avatarSize: CGFloat = 30

    var body: some View {
        HStack(spacing: 12) {
            // Primary ink, not heather: heather on its own wash is too faint in dark mode.
            Text(Self.initials(name))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(.primary))
                .frame(width: avatarSize, height: avatarSize)
                .background(Color(.heather600).opacity(0.15), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).foregroundStyle(Color(.foreground))
                if let detail {
                    Text(detail).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    static func initials(_ name: String) -> String {
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }
}

extension View {
    /// The search box of a picker sheet. On the Mac `.searchable` in a sheet is cut off by the title bar or sits above
    /// it, so a plain field leads the content instead. `drawer` keeps the iOS field always on show.
    @ViewBuilder
    func sheetSearch(_ text: Binding<String>, prompt: String, drawer: Bool = true) -> some View {
        #if os(macOS)
        VStack(spacing: 0) {
            TextField(prompt, text: text)
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            self
        }
        #else
        if drawer {
            searchable(text: text, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(prompt))
        } else {
            searchable(text: text)
        }
        #endif
    }
}

/// Search the server's users and pick one to assign. Before anything is typed, and offline, it lists the people already
/// known: those assigned in the task's project, then (online) the project's members. The pick is handed back through
/// `onPick`; TaskDetailView saves it once the sheet has gone, so a failure shows in the screen's own alert.
struct AssigneePickerSheet: View {
    let services: AppServices
    var taskLocalId: String?
    /// Already assigned: shown ticked and not offered again.
    let assigned: Set<Int>
    let onPick: (UserResponse) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var known: [UserResponse] = []
    @State private var results: [UserResponse] = []
    /// The query the results belong to, so "no match" only shows once a search has come back.
    @State private var searched: String?
    /// Why the last search failed, shown in place of the results.
    @State private var failure: String?

    var body: some View { sheetContent.macSheetFrame() }

    @ViewBuilder private var sheetContent: some View {
        NavigationStack {
            List(shown, id: \.id) { user in
                Button {
                    onPick(user)
                    dismiss()
                } label: {
                    HStack {
                        AssigneeRow(name: Self.displayName(user), detail: Self.handle(user))
                        Spacer()
                        if assigned.contains(user.id) {
                            Image(systemName: "checkmark").foregroundStyle(Color(.primary))
                                .accessibilityHidden(true)
                        }
                    }
                }
                .disabled(assigned.contains(user.id))
                .accessibilityValue(assigned.contains(user.id) ? "Already assigned" : "")
            }
            .criaSurface()
            .overlay { emptyState }
            .sheetSearch($query, prompt: "Name or username")
            .navigationTitle("Assign")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task(id: query) { await search() }
            .task { await loadKnown() }
        }
        .presentationDetents([.medium, .large])
    }

    /// The server's matches once they are in; until then, or when the search fails, the known people who match.
    private var shown: [UserResponse] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return known }
        if searched == trimmed, failure == nil { return results }
        return known.filter {
            $0.username.localizedCaseInsensitiveContains(trimmed) || Self.displayName($0).localizedCaseInsensitiveContains(trimmed)
        }
    }

    private func loadKnown() async {
        let store = services.store
        guard let taskLocalId, let projectId = (try? store.task(localId: taskLocalId))?.projectLocalId else { return }
        let assigneesByTask = (try? store.assigneesByTask(projectLocalId: projectId)) ?? [:]
        add(assigneesByTask.values.flatMap { $0 }.compactMap { person in
            person.username.flatMap { Self.user(id: person.userId, username: $0, name: person.displayName) }
        })
        // Members are online only: offline, the list stays as it is.
        guard let serverId = (try? store.project(localId: projectId))?.serverId,
              let members = try? await services.api.projectUsers(projectId: serverId) else { return }
        add(members.compactMap { Self.user(id: $0.serverId, username: $0.username, name: $0.name) })
    }

    private func add(_ people: [UserResponse]) {
        var seen = Set(known.map(\.id))
        let new = people.filter { seen.insert($0.id).inserted }
        known = (known + new).sorted { Self.displayName($0).localizedCaseInsensitiveCompare(Self.displayName($1)) == .orderedAscending }
    }

    /// `UserResponse` only comes from a decoder.
    private static func user(id: Int, username: String, name: String?) -> UserResponse? {
        var fields: [String: Any] = ["id": id, "username": username]
        fields["name"] = name
        guard let data = try? JSONSerialization.data(withJSONObject: fields) else { return nil }
        return try? JSONDecoder().decode(UserResponse.self, from: data)
    }

    @ViewBuilder
    private var emptyState: some View {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !shown.isEmpty {
            EmptyView()
        } else if trimmed.isEmpty {
            ContentUnavailableView("Find someone", systemImage: "person.crop.circle.badge.plus",
                                   description: Text("Type a name or username."))
        } else if let failure, searched == trimmed {
            ContentUnavailableView("Couldn’t search", systemImage: "exclamationmark.triangle", description: Text(failure))
        } else if searched == trimmed {
            ContentUnavailableView("Nobody matches ‘\(trimmed)’", systemImage: "person.slash")
        }
    }

    private func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            results = []
            searched = nil
            failure = nil
            return
        }
        try? await Task.sleep(for: .milliseconds(300))
        guard !Task.isCancelled else { return }
        do {
            let found = try await services.searchUsersOrThrow(trimmed)
            guard !Task.isCancelled else { return }
            results = found
            failure = nil
        } catch {
            guard !Task.isCancelled else { return }
            results = []
            failure = isOfflineError(error)
                ? "You're offline. Searching for people needs a connection."
                : ErrorMessage.text(for: error)
        }
        searched = trimmed
    }

    private static func displayName(_ user: UserResponse) -> String {
        guard let name = user.name, !name.isEmpty else { return user.username }
        return name
    }

    private static func handle(_ user: UserResponse) -> String? {
        guard let name = user.name, !name.isEmpty, name != user.username else { return nil }
        return "@\(user.username)"
    }
}
