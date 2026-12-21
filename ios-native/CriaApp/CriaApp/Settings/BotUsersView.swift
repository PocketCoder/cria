import CriaKit
import SwiftUI

/// Bots: users the account owns that sign in only with API tokens (Vikunja 2.4.0 and later). List, create, turn
/// off and on, delete; each bot's tokens are on its own screen.
struct BotUsersView: View {
    let services: AppServices
    @State private var bots: [BotUser] = []
    @State private var loaded = false
    @State private var errorMessage: String?
    @State private var creating = false
    @State private var pendingDelete: BotUser?

    var body: some View {
        List {
            Section {
                ForEach(bots) { bot in
                    NavigationLink { BotDetailView(services: services, bot: bot) { await load() } } label: { row(bot) }
                        .swipeActions(allowsFullSwipe: false) {
                            Button("Delete", role: .destructive) { pendingDelete = bot }
                        }
                }
            } footer: {
                Text("A bot can be assigned tasks and given its own API tokens, but cannot sign in with a password.")
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(Color(.destructive))
            } else if loaded && bots.isEmpty {
                Text("No bots yet.").foregroundStyle(Color(.mutedForeground))
            }
        }
        .criaSurface()
        .navigationTitle("Bots")
        .toolbar { Button("New", systemImage: "plus") { creating = true } }
        .sheet(isPresented: $creating) {
            NewBotSheet(services: services) { Task { await load() } }
        }
        .confirmationDialog(
            "Delete this bot?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible,
            presenting: pendingDelete
        ) { bot in
            Button("Delete \(bot.name.isEmpty ? bot.username : bot.name)", role: .destructive) { Task { await delete(bot) } }
        } message: { _ in
            Text("The bot, its tokens and everything it made are deleted on the server.")
        }
        .task { await load() }
    }

    private func row(_ bot: BotUser) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(bot.name.isEmpty ? bot.username : bot.name).font(Theme.rowTitle)
                if bot.isDisabled { CriaChip(text: "Off", tint: Color(.mutedForeground)) }
            }
            Text(bot.username).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
        }
    }

    private func load() async {
        do {
            bots = try await services.api.botUsers()
            errorMessage = nil
        } catch let error as ApiError where error.status == 404 {
            errorMessage = "This server has no bots. They need Vikunja 2.4 or later."
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
        loaded = true
    }

    private func delete(_ bot: BotUser) async {
        do {
            try await services.api.deleteBotUser(id: bot.id)
            await load()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}

/// One bot: its name, whether it is on, and its API tokens.
private struct BotDetailView: View {
    let services: AppServices
    @State var bot: BotUser
    let onChange: () async -> Void
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    LabeledContent("Username", value: bot.username)
                    Toggle("Active", isOn: Binding(get: { !bot.isDisabled }, set: { isOn in Task { await setActive(isOn) } }))
                } footer: {
                    if let errorMessage { Text(errorMessage).foregroundStyle(Color(.destructive)) }
                }
            }
            .criaSurface()
            .frame(maxHeight: 180)
            ApiTokensView(services: services, ownerId: bot.id, title: bot.name.isEmpty ? bot.username : bot.name)
        }
    }

    private func setActive(_ active: Bool) async {
        var changed = bot
        changed.status = active ? 0 : 2
        do {
            if let saved = try await services.api.updateBotUser(changed) { bot = saved } else { bot = changed }
            errorMessage = nil
            await onChange()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}

private struct NewBotSheet: View {
    let services: AppServices
    let onCreated: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var username = ""
    @State private var errorMessage: String?

    var body: some View { sheetContent.macSheetFrame() }

    private var sheetContent: some View {
        NavigationStack {
            Form {
                Section {
                    CriaTextField("Name", text: $name)
                    CriaTextField("Username", text: $username)
                } footer: {
                    Text("Saved as \(BotUser.username(from: username.isEmpty ? name : username)).")
                }
                if let errorMessage {
                    Section { Text(errorMessage).foregroundStyle(Color(.destructive)) }
                }
            }
            .criaSurface()
            .navigationTitle("New bot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { Task { await create() } }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func create() async {
        do {
            _ = try await services.api.createBotUser(name: name, username: username.isEmpty ? name : username)
            onCreated()
            dismiss()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
