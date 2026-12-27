import CriaKit
import SwiftUI

/// Screens pushed onto a navigation stack, on iOS and in the Mac's content column.
struct RouteDestination: View {
    let route: Route
    let services: AppServices

    var body: some View {
        switch route {
        case .project(let localId):
            ProjectScreen(services: services, projectLocalId: localId, title: "Project")
        case .favorites:
            TaskListView(services: services, source: .favorites, title: "Favourites")
        case .unread:
            TaskListView(services: services, source: .unread, title: "Unread")
        case .label(let localId):
            LabelTasksScreen(services: services, labelLocalId: localId)
        case .task(let localId):
            TaskDetailView(services: services, taskLocalId: localId)
        case .inbox:
            InboxScreen(services: services)
        case .savedFilter(let serverId):
            SavedFilterScreen(services: services, serverId: serverId)
        }
    }
}
