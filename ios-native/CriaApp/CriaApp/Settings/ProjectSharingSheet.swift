import CriaKit
import SwiftUI

/// Identifiable wrapper so a project can drive `.sheet(item:)`.
struct ProjectShareTarget: Identifiable {
    let project: ProjectRecord
    var id: String { project.localId }
}

/// A share removal waiting for the user's confirmation.
private struct PendingRemoval: Identifiable {
    let id = UUID()
    let title: String
    let confirmLabel: String
    let action: @MainActor () async throws -> Void
}

/// Who a project is shared with: users, teams and link shares. Online only.
struct ProjectSharingSheet: View {
    let services: AppServices
    let project: ProjectRecord
    @Environment(\.dismiss) private var dismiss
    @State private var users: [UserShare] = []
    @State private var teamShares: [TeamShare] = []
    @State private var links: [LinkShare] = []
    @State private var allTeams: [Team] = []
    @State private var frontendURL: String?
    @State private var serverURL = ""
    @State private var username = ""
    @State private var errorMessage: String?
    @State private var pendingRemoval: PendingRemoval?
    @State private var creatingLink = false

    private var projectId: Int { project.serverId ?? 0 }

    var body: some View { sheetContent.macSheetFrame() }

    @ViewBuilder private var sheetContent: some View {
        NavigationStack {
            Form {
                usersSection
                teamsSection
                linksSection
                if let errorMessage { Text(errorMessage).foregroundStyle(Color(.destructive)) }
            }
            .criaSurface()
            .navigationTitle("Share \(project.title)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task { await load() }
            .sheet(isPresented: $creatingLink) {
                NewLinkShareSheet { permission, name, password in
                    act {
                        try await services.api.createLinkShare(projectId: projectId, permission: permission, name: name, password: password)
                    }
                }
            }
            .confirmationDialog(
                "Remove this share?",
                isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } }),
                titleVisibility: .visible,
                presenting: pendingRemoval
            ) { removal in
                Button(removal.confirmLabel, role: .destructive) { act(removal.action) }
            } message: { removal in
                Text(removal.title)
            }
        }
    }

    @ViewBuilder
    private var unsyncedFooter: some View {
        if projectId == 0 {
            Text("This project has not synced to the server yet. Sharing works once it has.").font(Theme.caption)
        }
    }

    private var usersSection: some View {
        Section {
            ForEach(users) { share in
                permissionRow(share.name ?? share.username, share.permission) { level in
                    act { try await services.api.updateProjectUser(projectId: projectId, username: share.username, permission: level) }
                }
                .removeAction("Remove") {
                    pendingRemoval = PendingRemoval(
                        title: "\(share.name ?? share.username) will lose access to this project.", confirmLabel: "Remove"
                    ) { try await services.api.removeProjectUser(projectId: projectId, username: share.username) }
                }
            }
            HStack {
                CriaTextField("Add by username", text: $username).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .disabled(projectId == 0)
                Button("Add") {
                    let target = username
                    username = ""
                    act { try await services.api.addProjectUser(projectId: projectId, username: target, permission: .read) }
                }
                .disabled(username.isEmpty || projectId == 0)
            }
        } header: {
            Text("People")
        } footer: {
            unsyncedFooter
        }
    }

    private var unsharedTeams: [Team] {
        allTeams.filter { team in !teamShares.contains { $0.serverId == team.serverId } }
    }

    /// Hidden when there is no team to list or add, or it would be a bare heading.
    @ViewBuilder private var teamsSection: some View {
        if !teamShares.isEmpty || !unsharedTeams.isEmpty { teamRows }
    }

    private var teamRows: some View {
        Section("Teams") {
            ForEach(teamShares) { share in
                permissionRow(share.name, share.permission) { level in
                    act { try await services.api.updateProjectTeam(projectId: projectId, teamId: share.serverId, permission: level) }
                }
                .removeAction("Remove") {
                    pendingRemoval = PendingRemoval(
                        title: "Members of \(share.name) will lose access to this project.", confirmLabel: "Remove"
                    ) { try await services.api.removeProjectTeam(projectId: projectId, teamId: share.serverId) }
                }
            }
            let unshared = unsharedTeams
            if !unshared.isEmpty {
                Menu("Add team") {
                    ForEach(unshared) { team in
                        Button(team.name) {
                            act { try await services.api.addProjectTeam(projectId: projectId, teamId: team.serverId, permission: .read) }
                        }
                    }
                }
            }
        }
    }

    private var linksSection: some View {
        Section {
            ForEach(links) { share in
                let url = ShareLinks.url(serverURL: serverURL, frontendURL: frontendURL, hash: share.hash)
                ShareLink(item: url) {
                    VStack(alignment: .leading) {
                        Text(share.name ?? share.hash).font(Theme.rowTitle)
                        Text("\(share.permission.label)\(share.hasPassword ? ", password protected" : "")")
                            .font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                    }
                }
                .removeAction("Delete") {
                    pendingRemoval = PendingRemoval(
                        title: "Anyone with this link will lose access.", confirmLabel: "Delete link"
                    ) { try await services.api.deleteLinkShare(projectId: projectId, shareId: share.id) }
                }
            }
            Button("New link…") { creatingLink = true }
                .disabled(projectId == 0)
        } header: {
            Text("Links")
        } footer: {
            unsyncedFooter
        }
    }

    private func permissionRow(_ title: String, _ current: SharePermission, set: @escaping (SharePermission) -> Void) -> some View {
        Menu {
            ForEach(SharePermission.allCases, id: \.self) { level in
                Button(level.label) { set(level) }
            }
        } label: {
            HStack {
                Text(title).foregroundStyle(Color(.foreground))
                Spacer()
                Text(current.label).foregroundStyle(Color(.mutedForeground))
            }
        }
    }

    private func load() async {
        guard projectId != 0 else { return }
        do {
            users = try await services.api.projectUsers(projectId: projectId)
            teamShares = try await services.api.projectTeams(projectId: projectId)
            links = try await services.api.linkShares(projectId: projectId)
            allTeams = try await services.api.teams()
            frontendURL = try? await services.api.info().frontendURL
            serverURL = await services.api.serverBase() ?? ""
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    /// Runs a server action and reloads. The error is set after the reload, which would otherwise clear it.
    private func act(_ action: @escaping @MainActor () async throws -> Void) {
        Task {
            errorMessage = nil
            var failure: String?
            do {
                try await action()
            } catch {
                failure = ErrorMessage.text(for: error)
            }
            await load()
            if let failure { errorMessage = failure }
        }
    }
}

private extension View {
    /// Swipe to remove, plus the same on right-click on the Mac, whose grouped forms have no swipe.
    func removeAction(_ title: String, perform: @escaping () -> Void) -> some View {
        swipeActions(allowsFullSwipe: false) { Button(title, role: .destructive, action: perform) }
            #if os(macOS)
            .contextMenu { Button(title, role: .destructive, action: perform) }
            #endif
    }
}
