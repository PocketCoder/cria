import CriaKit
import SwiftUI

/// Settings > Connections: the ways other apps reach this account.
struct ConnectionsSections: View {
    let services: AppServices
    let model: SettingsModel

    var body: some View {
        Section {
            SettingsLinkRow("API tokens") { ApiTokensView(services: services) }
            SettingsLinkRow("CalDAV") { CaldavTokensView(services: services, username: model.username) }
            SettingsLinkRow("AI assistants (MCP)") { McpConnectView(services: services) }
            SettingsLinkRow("Bots") { BotUsersView(services: services) }
        } footer: {
            Text("Let other apps read and change your tasks.")
        }
    }
}
