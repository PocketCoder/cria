import CriaKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// API tokens: list, create with chosen permissions (the secret is shown once), delete. With `ownerId`, a bot's
/// tokens (`BotUsersView`).
struct ApiTokensView: View {
    let services: AppServices
    var ownerId: Int?
    var title = "API tokens"
    @State private var tokens: [ApiToken] = []
    @State private var errorMessage: String?
    @State private var creating = false
    @State private var secret: String?
    @State private var copied = false
    @State private var pendingDelete: ApiToken?
    @Environment(\.dateDisplay) private var dateDisplay

    var body: some View {
        List {
            if let secret {
                Section("New token (shown once)") {
                    Text(secret).font(.system(.footnote, design: .monospaced)).textSelection(.enabled)
                    Button(copied ? "Copied" : "Copy token", systemImage: "doc.on.doc") {
                        Pasteboard.copy(secret)
                        copied = true
                    }
                }
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(Color(.destructive))
            }
            ForEach(tokens) { token in
                VStack(alignment: .leading) {
                    HStack(spacing: 6) {
                        Text(token.title).font(Theme.rowTitle)
                        if token.isMCP { CriaChip(text: "MCP", tint: Color(.info)) }
                    }
                    Text(token.expiresAt.map { "Expires \(SettingsDate.label($0, display: dateDisplay))" } ?? "No expiry")
                        .font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                }
                .swipeActions(allowsFullSwipe: false) {
                    Button("Delete", role: .destructive) { pendingDelete = token }
                }
            }
        }
        .criaSurface()
        .navigationTitle(title)
        .toolbar { Button("New", systemImage: "plus") { creating = true } }
        .sheet(isPresented: $creating) {
            NewApiTokenSheet(services: services, ownerId: ownerId) { created in
                secret = created?.token
                copied = false
                Task { await load() }
            }
        }
        .confirmationDialog(
            "Delete this token?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { token in
            Button("Delete \(token.title)", role: .destructive) { Task { await delete(token) } }
        } message: { _ in
            Text("Anything using it will stop working.")
        }
        .task { await load() }
    }

    private func load() async {
        do {
            tokens = try await services.api.apiTokens(ownerId: ownerId)
            errorMessage = nil
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    private func delete(_ token: ApiToken) async {
        do {
            try await services.api.deleteApiToken(id: token.id)
            await load()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}

struct NewApiTokenSheet: View {
    let services: AppServices
    var ownerId: Int?
    let onCreated: (ApiToken?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var expiry = Calendar.cria.date(byAdding: .year, value: 1, to: Date()) ?? Date()
    @State private var groups: [PermissionGroup] = []
    @State private var selected = Set<String>()
    @State private var errorMessage: String?
    @State private var routesError: String?
    @State private var routesLoaded = false

    var body: some View { sheetContent.macSheetFrame() }

    @ViewBuilder private var sheetContent: some View {
        NavigationStack {
            Form {
                Section {
                    CriaTextField("Title", text: $title)
                    DatePicker("Expires", selection: $expiry, displayedComponents: .date)
                }
                routesSection
                ForEach(groups, id: \.group) { group in
                    Section(group.group) {
                        ForEach(group.permissions, id: \.id) { option in
                            Toggle(option.label, isOn: binding(option.id))
                        }
                    }
                }
                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(Color(.destructive)) }
                }
            }
            .criaSurface()
            .navigationTitle("New token")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { Task { await create() } }
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || selected.isEmpty)
                }
            }
            .task { await loadRoutes() }
        }
    }

    /// The permission list comes from the server; without it nothing can be selected and Create stays off.
    @ViewBuilder
    private var routesSection: some View {
        if let routesError {
            Section {
                Text("Couldn\u{2019}t load the permission list: \(routesError)").foregroundStyle(Color(.destructive))
                Button("Retry") { Task { await loadRoutes() } }
            }
        } else if !routesLoaded {
            Section { ProgressView() }
        }
    }

    private func loadRoutes() async {
        routesError = nil
        do {
            groups = ApiTokenPermissions.groups(fromRoutes: try await services.api.apiRoutes())
            routesLoaded = true
        } catch {
            routesError = ErrorMessage.text(for: error)
        }
    }

    private func binding(_ identifier: String) -> Binding<Bool> {
        Binding(
            get: { selected.contains(identifier) },
            set: { isOn in
                if isOn { selected.insert(identifier) } else { selected.remove(identifier) }
            }
        )
    }

    private func create() async {
        let permissions = ApiTokenPermissions.permissions(fromSelection: Array(selected))
        let stamp = expiry.formatted(.iso8601)
        do {
            let created = try await services.api.createApiToken(
                title: title, expiresAt: stamp, permissions: permissions, ownerId: ownerId
            )
            onCreated(created)
            dismiss()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
