import CriaKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// A project with its views: the project's name as a large title, an open count and a row of view pills under
/// it, then the selected view. List-shaped views carry the header in their scroll content (like Today); the board
/// and the timeline pin it above. A project background shows as a banner in the header.
struct ProjectScreen: View {
    let services: AppServices
    let projectLocalId: String
    /// Shown only while the project's own title cannot be read.
    let title: String
    @State private var live: LiveValue<ProjectScreenData>
    @State private var selectedId: String?
    @State private var managing = false
    @State private var showingInfo = false
    @State private var background: PlatformImage?
    /// The project showed a banner before (or has one cached): keep its height while the image decodes.
    @State private var expectsBackground: Bool
    /// Bumped when the background changes elsewhere, to reload it.
    @State private var backgroundRevision = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(services: AppServices, projectLocalId: String, title: String) {
        self.services = services
        self.projectLocalId = projectLocalId
        self.title = title
        // Opens on the view last used in this project, as Vikunja-web does (kept on this device).
        _selectedId = State(initialValue: ProjectViewMemory.remembered(projectLocalId: projectLocalId))
        let store = services.store
        // Read once here, synchronously (views, the project row and a COUNT: small), so the header, the view picker
        // and the selected view are right on the first frame. Starting empty made them pop in a frame later, and
        // switched the list from the no-views branch to the List view's, rebuilding it and restarting its read.
        let seed = (try? ProjectScreenData.read(store, projectLocalId: projectLocalId)) ?? ProjectScreenData()
        _expectsBackground = State(
            initialValue: ProjectBackgroundLoader.expectsImage(services: services, serverId: seed.project?.serverId)
        )
        _live = State(initialValue: LiveValue(initial: seed) {
            observeStore(store, kinds: [.views, .projects, .tasks]) { reading in
                try ProjectScreenData.read(reading, projectLocalId: projectLocalId)
            }
        })
    }

    private var views: [ViewRecord] { live.value.views }

    private var current: ViewRecord? {
        // The account's default view (Vikunja's Settings > Default view) applies until a view has been chosen here.
        let stored = UserDefaults.standard.string(forKey: GeneralSettings.defaultViewDefaultsKey)
        return ProjectViewMemory.choose(
            remembered: selectedId, among: views, defaultView: stored ?? GeneralSettings.defaultDefaultView
        )
    }

    /// Switches view and remembers the choice for next time.
    private func select(_ localId: String?) {
        selectedId = localId
        guard let localId else { return }
        ProjectViewMemory.remember(localId, projectLocalId: projectLocalId)
        // For the account's other devices, when this one takes part (it does nothing otherwise).
        let services = self.services, projectLocalId = self.projectLocalId
        Task { await services.pushProjectView(projectLocalId: projectLocalId, viewLocalId: localId) }
    }

    private var canManage: Bool {
        ViewManagement.canManageViews(projectServerId: live.value.project?.serverId)
    }

    /// The Info pill's action; none until the project has loaded.
    private var infoAction: (() -> Void)? {
        guard live.value.project != nil else { return nil }
        return { showingInfo = true }
    }

    private var header: ProjectHeader {
        #if os(macOS)
        var header = baseHeader
        header.macTitle = live.value.project?.title ?? title
        header.macProject = live.value.project
        header.macProjectLocalId = projectLocalId
        header.macServices = services
        header.macShowsInfoToggle = (current?.viewKind ?? .list) == .list
        return header
        #else
        return baseHeader
        #endif
    }

    private var baseHeader: ProjectHeader {
        ProjectHeader(
            views: views,
            selectedId: current?.localId,
            colour: Color(hexString: live.value.project?.hexColor),
            openCount: live.value.openCount,
            canManage: canManage,
            onSelect: { id in withAnimation(reduceMotion ? nil : .snappy) { select(id) } },
            onManage: { managing = true },
            onInfo: infoAction,
            background: background,
            reservesBanner: expectsBackground
        )
    }

    var body: some View {
        content
            // The sync keeps the board on screen fresh every minute; the others wait for the slower full refresh.
            .task(id: projectLocalId) { await services.coordinator.setOpenProject(projectLocalId) }
            .onDisappear {
                let coordinator = services.coordinator, closed = projectLocalId
                Task { await coordinator.closeProject(closed) }
            }
            .navigationTitle(live.value.project?.title ?? title)
            #if os(macOS)
            // `MacProjectHeader` shows the title in the content, as Today and Upcoming do.
            .macHidesWindowTitle()
            #endif
            .navigationBarTitleDisplayMode(.large)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let project = live.value.project, project.isArchived {
                    ArchivedProjectBanner(services: services, project: project)
                }
            }
            .sheet(isPresented: $managing) {
                ManageViewsSheet(services: services, projectLocalId: projectLocalId, views: views) { deletedId in
                    select(ViewManagement.viewAfterDelete(views.map(\.slot), deletedId: deletedId))
                }
            }
            .sheet(isPresented: $showingInfo) {
                ProjectInfoSheet(services: services, projectLocalId: projectLocalId)
            }
            .task { await live.run() }
            .task(id: "\(live.value.project?.serverId ?? 0)-\(backgroundRevision)") { await loadBackground() }
            .onReceive(NotificationCenter.default.publisher(for: .criaProjectBackgroundChanged)) { note in
                if let serverId = note.object as? Int, serverId == live.value.project?.serverId { backgroundRevision += 1 }
            }
            // The Mac's View menu and g-key shortcuts.
            .onReceive(NotificationCenter.default.publisher(for: .criaProjectViewCommand)) { note in
                guard let kind = note.object as? String, let match = views.first(where: { $0.viewKind.rawValue == kind }) else { return }
                select(match.localId)
            }
            #if os(macOS)
            .toolbar { viewPicker }
            #endif
    }

    #if os(macOS)
    /// The Mac's view picker in the toolbar, bound to the view on screen (`MacViewPicker`).
    @ToolbarContentBuilder private var viewPicker: some ToolbarContent {
        if views.count > 1 {
            ToolbarItem(placement: .primaryAction) {
                MacViewPicker(views: views, selectedId: current?.localId) { id in
                    withAnimation(reduceMotion ? nil : .snappy) { select(id) }
                }
            }
        }
    }
    #endif

    /// Cached copy first, then the server's; nothing for a project that has not synced yet.
    private func loadBackground() async {
        guard let serverId = live.value.project?.serverId else {
            background = nil
            return
        }
        await ProjectBackgroundLoader.load(services: services, serverId: serverId) { image in
            withAnimation(.easeOut(duration: 0.25)) {
                background = image
                expectsBackground = image != nil
            }
        }
    }

    @ViewBuilder private var content: some View {
        if let view = current {
            switch view.viewKind {
            case .kanban:
                PinnedProjectHeader(header: header) {
                    KanbanBoardView(services: services, view: view)
                }
                .id(view.localId)
                #if os(macOS)
                // The list's New Task button, which iOS covers with each column's own add row.
                .quickAdd(services: services, contextProjectId: projectLocalId)
                #endif
            case .table:
                TableViewScreen(services: services, projectLocalId: projectLocalId, viewLocalId: view.localId, header: header)
                    .id(view.localId)
            case .gantt:
                PinnedProjectHeader(header: header) {
                    GanttScreen(services: services, projectLocalId: projectLocalId, projectColour: live.value.project?.hexColor)
                }
                .id(view.localId)
                #if os(macOS)
                .quickAdd(services: services, contextProjectId: projectLocalId)
                #endif
            case .list:
                ProjectListView(services: services, projectLocalId: projectLocalId, header: header).id(view.localId)
            }
        } else {
            ProjectListView(services: services, projectLocalId: projectLocalId, header: header)
        }
    }
}
