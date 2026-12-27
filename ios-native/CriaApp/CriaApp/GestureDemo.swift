import CriaKit
import SwiftUI

struct GestureDemo: View {
    let api: ApiClient
    let screen: String
    @State private var services: AppServices?
    @State private var project: ProjectRecord?
    @State private var board: ViewRecord?
    @State private var navigation = NavigationModel()
    @State private var undo = UndoCenter()
    @State private var preferences = LocalPreferences()

    var body: some View {
        NavigationStack {
            if let services, let project, let board {
                Group {
                    if screen == "board" {
                        KanbanBoardView(services: services, view: board)
                    } else {
                        GanttScreen(services: services, projectLocalId: project.localId)
                    }
                }
                .navigationTitle(project.title).navigationBarTitleDisplayMode(.inline)
            } else { ProgressView() }
        }
        .environment(navigation).environment(undo).environment(\.preferences, preferences)
        .task { try? await seed() }
    }

    private func seed() async throws {
        let store = CriaStore(database: try CriaDatabase.inMemory())
        let made = await AppServices(api: api, store: store, blobDirectory: FileManager.default.temporaryDirectory)
        let project = try store.createProject(ProjectInput(title: "Bakery"))
        let view = try store.createView(projectLocalId: project.localId, ViewInput(title: "Board", viewKind: .kanban))
        let names = ["To do", "Doing", "Review", "Waiting", "Shipped"]
        let buckets = try names.map { try store.createBucket(BucketInput(title: $0, viewLocalId: view.localId)) }
        let today = Int(Date().timeIntervalSince1970 / 86_400)
        let tasks = [("Alpha", 0), ("Bravo", 0), ("Charlie", 0), ("Delta", 1), ("Echo", 1), ("Foxtrot", 2)]
        for (offset, item) in tasks.enumerated() {
            let task = try store.createTask(TaskInput(title: item.0, projectLocalId: project.localId, priority: offset % 5))
            try store.setTaskBucket(taskLocalId: task.localId, viewLocalId: view.localId, bucketLocalId: buckets[item.1].localId, position: Double(offset + 1) * 1024)
            if item.0 == "Foxtrot" {
                _ = try store.updateTask(localId: task.localId, patch: TaskPatch(dueDate: GanttTree.iso(fromDay: today + 1)))
            } else {
                try store.setGanttDates(taskLocalId: task.localId, start: today - 1, end: today + 1)
            }
        }
        preferences.custom.listSections[Customisation.iconKey(serverId: nil, localId: project.localId)] = "local:" + view.localId
        self.project = project; board = view; services = made
    }
}
