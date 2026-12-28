import CriaKit
import SwiftUI

/// AI assistants (MCP): Vikunja 2.7.0 and later serve an MCP endpoint that takes an API token with `mcp` access.
/// This screen shows the endpoint, makes such a token from one of the server's presets, and lists the ones made.
struct McpConnectView: View {
    let services: AppServices
    @State private var connection: McpConnection?
    @State private var tokens: [ApiToken] = []
    @State private var errorMessage: String?
    @State private var title = "AI assistant"
    @State private var preset = McpConnection.Preset.typed
    @State private var expiry = Calendar.cria.date(byAdding: .month, value: 3, to: Date()) ?? Date()
    @State private var secret: String?
    @State private var copied: String?
    @State private var working = false
    @Environment(\.dateDisplay) private var dateDisplay

    var body: some View {
        Form {
            if let connection {
                Section {
                    copyRow("Endpoint", value: connection.endpoint)
                } header: {
                    Text("Server")
                } footer: {
                    Text("Paste the endpoint and a token into your assistant's MCP settings, as a bearer token.")
                }
                if let secret {
                    Section("New token (shown once)") { copyRow("Token", value: secret) }
                }
                newTokenSection
                if !tokens.isEmpty {
                    Section("Tokens with MCP access") {
                        ForEach(tokens) { token in
                            LabeledContent(token.title, value: expiry(of: token))
                        }
                    }
                }
            } else if errorMessage == nil {
                Section { ProgressView() }
            }
            if let errorMessage {
                Section { Text(errorMessage).foregroundStyle(Color(.destructive)) }
            }
        }
        .criaSurface()
        .navigationTitle("AI assistants (MCP)")
        .task { await load() }
    }

    private var newTokenSection: some View {
        Section {
            CriaTextField("Name", text: $title)
            Picker("Access", selection: $preset) {
                ForEach(McpConnection.Preset.allCases) { Text($0.title).tag($0) }
            }
            DatePicker("Expires", selection: $expiry, displayedComponents: .date)
            Button(working ? "Creating…" : "Create token") { Task { await create() } }
                .disabled(working || title.trimmingCharacters(in: .whitespaces).isEmpty)
        } header: {
            Text("New token")
        } footer: {
            Text("Read and edit is what Vikunja's web app suggests. Everything also lets the assistant delete.")
        }
    }

    private func expiry(of token: ApiToken) -> String {
        token.expiresAt.map { "Expires \(SettingsDate.label($0, display: dateDisplay))" } ?? "No expiry"
    }

    private func copyRow(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(value).font(.system(.footnote, design: .monospaced)).textSelection(.enabled)
            Button(copied == label ? "Copied" : "Copy \(label.lowercased())", systemImage: "doc.on.doc") {
                Pasteboard.copy(value)
                copied = label
            }
        }
    }

    private func load() async {
        do {
            connection = try await services.api.mcpConnection()
            tokens = try await services.api.apiTokens().filter(\.isMCP)
            errorMessage = connection == nil ? "The server did not say where its MCP endpoint is." : nil
        } catch let error as ApiError where error.status == 404 {
            errorMessage = "This server has no MCP endpoint. It needs Vikunja 2.7 or later."
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    private func create() async {
        guard let connection else { return }
        working = true
        defer { working = false }
        do {
            let routes = try await services.api.apiRoutes()
            let created = try await services.api.createApiToken(
                title: title, expiresAt: expiry.formatted(.iso8601),
                permissions: connection.permissions(for: preset, routes: routes)
            )
            secret = created?.token
            copied = nil
            tokens = try await services.api.apiTokens().filter(\.isMCP)
            errorMessage = nil
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
