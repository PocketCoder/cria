import CriaKit
import PhotosUI
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Settings > Account: the name and picture others see, and who can find this account.
struct AccountSections: View {
    let services: AppServices
    let model: SettingsModel
    /// Nil until the server has answered.
    @State private var provider: AvatarProvider?

    var body: some View {
        Section {
            SettingsLinkRow("Name", value: model.general.name.isEmpty ? model.username : model.general.name) {
                NameSettingsView(model: model)
            }
            SettingsLinkRow("Picture", value: provider?.title ?? "") {
                PictureSettingsView(services: services, model: model, provider: $provider)
            }
        }
        .task { provider = (try? await services.api.avatarProvider()).map { AvatarProvider(rawValue: $0) ?? .standard } }
        Section {
            Toggle("By email", isOn: byEmail)
            Toggle("By name", isOn: byName)
        } header: {
            Text("Who can find you")
        } footer: {
            Text("Lets other people on this server find you when they share a project.")
        }
        .disabled(!model.loaded)
    }

    // Bindings built outside the view builder (see `NewTasksSections`).
    private var byEmail: Binding<Bool> {
        Binding(
            get: { model.general.discoverableByEmail },
            set: { value in
                Task { await model.save(GeneralSettings.changeDiscoverableByEmail(value)) { $0.discoverableByEmail = value } }
            }
        )
    }

    private var byName: Binding<Bool> {
        Binding(
            get: { model.general.discoverableByName },
            set: { value in
                Task { await model.save(GeneralSettings.changeDiscoverableByName(value)) { $0.discoverableByName = value } }
            }
        )
    }
}

/// The initials shown for a name when there is no picture.
struct AccountInitials: View {
    let name: String

    private var initials: String {
        let letters = name.split(separator: " ").prefix(2).compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    var body: some View {
        Text(initials)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Color(.primary))
            .frame(width: 48, height: 48)
            .background(Color(.primarySoft), in: Circle())
            .accessibilityHidden(true)
    }
}

/// Settings > Account > Name.
private struct NameSettingsView: View {
    /// Shared with the Settings screen, so its account card shows a saved name straight away.
    let model: SettingsModel
    @State private var name = ""
    /// True once the user has edited the field; the server's name no longer overwrites it.
    @State private var nameTouched = false

    var body: some View {
        SettingsScreen("Name", model: model) {
            Section {
                CriaTextField("Display name", text: editedName)
                    .submitLabel(.done)
                    .onSubmit { saveName() }
                    .disabled(!model.loaded)
                Button("Save name") { saveName() }
                    .disabled(pendingName == nil)
            } footer: {
                Text("Shown on tasks you create and to people you share with.")
            }
        }
        .onChange(of: model.general.name, initial: true) { _, serverName in
            if !nameTouched { name = serverName }
        }
        // Leaving with an unsaved edit saves it, as tapping Save would.
        .onDisappear { saveName() }
    }

    private var editedName: Binding<String> {
        Binding(get: { name }, set: { text in name = text; nameTouched = true })
    }

    /// The trimmed name to save: non-empty and changed, and only once the server's settings have loaded (before that
    /// the field cannot be compared with anything). Nil when there is nothing to save.
    private var pendingName: String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard model.loaded, !trimmed.isEmpty, trimmed != model.general.name else { return nil }
        return trimmed
    }

    private func saveName() {
        guard let trimmed = pendingName else { return }
        name = trimmed
        Task {
            if await model.save(GeneralSettings.changeName(trimmed), apply: { $0.name = trimmed }) { nameTouched = false }
        }
    }
}

/// Settings > Account > Picture: where the picture comes from, and a photo to upload.
private struct PictureSettingsView: View {
    let services: AppServices
    let model: SettingsModel
    @Binding var provider: AvatarProvider?
    @State private var avatar: PlatformImage?
    @State private var picked: PhotosPickerItem?
    @State private var uploading = false
    @State private var errorMessage: String?

    var body: some View {
        SettingsScreen("Picture", model: model) {
            Section {
                preview.frame(maxWidth: .infinity).padding(.vertical, 8)
            }
            Section {
                Picker("Picture", selection: choice) {
                    ForEach(AvatarProvider.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .disabled(provider == nil)
                if provider == .upload {
                    PhotosPicker(selection: $picked, matching: .images) {
                        HStack {
                            Text(uploading ? "Uploading\u{2026}" : "Choose image")
                            Spacer()
                            if uploading { ProgressView() }
                        }
                    }
                    .disabled(uploading)
                }
            }
            SettingsErrorSection(message: errorMessage)
        }
        .task { await load() }
        .onChange(of: picked) { _, item in
            guard let item else { return }
            Task { await upload(item) }
        }
    }

    @ViewBuilder
    private var preview: some View {
        if let avatar {
            Image(platformImage: avatar).resizable().scaledToFill()
                .frame(width: 96, height: 96).clipShape(Circle())
                .accessibilityLabel("Your picture")
        } else {
            AccountInitials(name: model.general.name.isEmpty ? model.username : model.general.name)
        }
    }

    private var choice: Binding<AvatarProvider> {
        Binding(get: { provider ?? .standard }, set: { value in changeProvider(value) })
    }

    private func load() async {
        await model.loadIfNeeded()
        // The row behind this screen may not have had its answer.
        if provider == nil, let raw = try? await services.api.avatarProvider() {
            provider = AvatarProvider(rawValue: raw) ?? .standard
        }
        await loadAvatar()
    }

    private func loadAvatar() async {
        // `avatar(username:)` answers nil for a 404 or a non-image body. The server's initials, marble and default
        // pictures are SVG, which the platform image types do not read, so those keep the initials.
        guard !model.username.isEmpty, let data = try? await services.api.avatar(username: model.username),
              let image = PlatformImage(data: data), image.size.width > 0 else {
            avatar = nil
            return
        }
        avatar = image
    }

    private func changeProvider(_ choice: AvatarProvider) {
        let previous = provider
        provider = choice
        Task {
            do {
                try await services.api.setAvatarProvider(choice.rawValue)
                errorMessage = nil
                await loadAvatar()
            } catch {
                provider = previous
                errorMessage = ErrorMessage.text(for: error)
            }
        }
    }

    private func upload(_ item: PhotosPickerItem) async {
        defer { picked = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            errorMessage = "Could not open that photo."
            return
        }
        uploading = true
        defer { uploading = false }
        // iPhone photos are HEIC, which Vikunja rejects as "not an image": send a downscaled JPEG whatever was picked.
        guard let jpeg = AvatarImage.jpeg(from: data) else {
            errorMessage = "That file is not an image Cria can read."
            return
        }
        do {
            try await services.api.uploadAvatar(fileName: "avatar.jpg", mime: "image/jpeg", bytes: jpeg)
            errorMessage = nil
            await loadAvatar()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
