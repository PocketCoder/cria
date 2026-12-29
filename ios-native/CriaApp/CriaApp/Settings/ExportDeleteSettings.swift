import CriaKit
import SwiftUI

/// Settings > Sync and data > Export: asks the server for a ZIP of everything, then downloads it. Needs the password.
struct ExportSettingsView: View {
    let services: AppServices
    @State private var status: ExportStatus?
    @State private var exportPassword = ""
    @State private var exporting = false
    @State private var exportFile: URL?
    @State private var exportError: String?

    var body: some View {
        Form { exportSection }
            .criaSurface()
            .tint(Color(.primary))
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .task { status = try? await services.api.exportStatus() }
    }

    private var exportSection: some View {
        Section {
            SecureField("Current password", text: $exportPassword)
            Button(exporting ? "Working\u{2026}" : "Request export") { Task { await requestExport() } }
                .disabled(exporting || exportPassword.isEmpty)
            Button("Download export") { Task { await download() } }
                .disabled(exporting || exportPassword.isEmpty)
            if let exportFile {
                ShareLink(item: exportFile) { Label("Share export", systemImage: "square.and.arrow.up") }
            }
            if let exportError { Text(exportError).font(Theme.caption).foregroundStyle(Color(.destructive)) }
        } footer: {
            Text([status?.summary, "Export all your tasks, projects and settings as a ZIP file."]
                .compactMap { $0 }.joined(separator: "\n"))
        }
    }

    private func requestExport() async {
        exporting = true
        defer { exporting = false }
        do {
            try await services.api.requestExport(password: exportPassword)
            status = try? await services.api.exportStatus()
            exportError = nil
        } catch {
            exportError = ErrorMessage.text(for: error)
        }
    }

    private func download() async {
        exporting = true
        defer { exporting = false }
        do {
            let data = try await services.api.downloadExport(password: exportPassword)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("vikunja-export.zip")
            try data.write(to: url, options: .atomic)
            exportFile = url
            exportError = nil
        } catch {
            exportError = ErrorMessage.text(for: error)
        }
    }
}

/// Settings > Sync and data > Delete account. The server emails a link and deletes nothing until it is followed.
struct DeleteAccountView: View {
    let services: AppServices
    @Environment(\.dateDisplay) private var dateDisplay
    @State private var deletionScheduled: String?
    /// Shown after a request: Vikunja emails a confirmation link and deletes nothing until it is followed.
    @State private var deletionNotice: String?
    @State private var deletePassword = ""
    @State private var confirmingDelete = false
    @State private var deleteError: String?

    var body: some View {
        Form { deletionSections }
            .criaSurface()
            .tint(Color(.primary))
            .navigationTitle("Delete account")
            .navigationBarTitleDisplayMode(.inline)
            .task { await load() }
            .confirmationDialog(
                "Delete your account?", isPresented: $confirmingDelete, titleVisibility: .visible
            ) {
                Button("Delete account", role: .destructive) { Task { await requestDeletion() } }
            } message: {
                Text("The server emails you a link to confirm. Nothing is deleted until you follow it, and you stay signed in.")
            }
    }

    @ViewBuilder
    private var deletionSections: some View {
        if let deletionScheduled {
            Section {
                Text("Deletion scheduled for \(display(deletionScheduled)). Check your email to confirm.")
                    .foregroundStyle(Color(.warningText))
                SecureField("Current password", text: $deletePassword)
                Button("Cancel deletion") { Task { await cancelDeletion() } }
                    .disabled(deletePassword.isEmpty)
                if let deleteError { Text(deleteError).font(Theme.caption).foregroundStyle(Color(.destructive)) }
            }
        } else {
            Section {
                SecureField("Current password", text: $deletePassword)
                if let deletionNotice { AccountFeedback(message: deletionNotice, succeeded: true) }
                if let deleteError { Text(deleteError).font(Theme.caption).foregroundStyle(Color(.destructive)) }
            } footer: {
                Text("Permanently deletes your account and all data. The server sends a confirmation email.")
            }
            Section {
                Button("Request account deletion", role: .destructive) { confirmingDelete = true }
                    .frame(maxWidth: .infinity)
                    .disabled(deletePassword.isEmpty)
            }
        }
    }

    private func display(_ stamp: String) -> String {
        SessionDates.parse(stamp).map { DueDates.fullLabel($0, display: dateDisplay) } ?? stamp
    }

    private func load() async {
        let user: JSONValue? = try? await services.api.get("/user")
        deletionScheduled = normaliseDate(user?["deletion_scheduled_at"]?.stringValue)
    }

    private func requestDeletion() async {
        do {
            try await services.api.requestDeletion(password: deletePassword)
            deleteError = nil
            deletePassword = ""
            // No sign-out and no wipe: the account stays until the emailed link is followed, and unsynced changes
            // still need to reach the server. Re-read the user so "deletion scheduled" shows if the server reports it.
            deletionNotice = "We emailed you a confirmation link. Your account is deleted only once you follow it."
            await load()
        } catch {
            deleteError = ErrorMessage.text(for: error)
        }
    }

    private func cancelDeletion() async {
        do {
            try await services.api.cancelDeletion(password: deletePassword)
            deleteError = nil
            deletePassword = ""
            deletionScheduled = nil
            deletionNotice = nil
        } catch {
            deleteError = ErrorMessage.text(for: error)
        }
    }
}
