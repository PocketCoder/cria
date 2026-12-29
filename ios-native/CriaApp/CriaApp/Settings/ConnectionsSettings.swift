import CriaKit
import SwiftUI

/// Settings > Connections: the ways other apps reach this account.
struct ConnectionsSections: View {
    let services: AppServices
    let model: SettingsModel

    var body: some View {
        Section {
            SettingsLink("API tokens") { ApiTokensView(services: services) }
            SettingsLink("CalDAV") { CaldavTokensView(services: services, username: model.username) }
            SettingsLink("AI assistants (MCP)") { McpConnectView(services: services) }
            SettingsLink("Bots") { BotUsersView(services: services) }
        } footer: {
            Text("Let other apps read and change your tasks.")
        }
    }
}
