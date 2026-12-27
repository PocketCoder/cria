import CriaKit
import SwiftUI
import UniformTypeIdentifiers

/// The sidebar and the shared screens for the selection, with the open task in a panel over them. Task rows open into
/// the panel (through `taskOpener`) instead of pushing.
struct MacShellView: View {
    let services: AppServices
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    @Binding var pendingURL: URL?
    @State private var actions = MacActions()
    @State private var navigation = NavigationModel()
    @State private var undoCenter = UndoCenter()
    @State private var inbox = NotificationInbox()
    @State private var firstSync = FirstSyncGate()
    /// Design system v2: the task open as a card in its list; ⌘I opens it in the floating inspector.
    @State private var inlineTask = InlineTaskState()
    @Environment(\.scenePhase) private var scenePhase
    /// A share link has no account, so no notifications to poll.
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false
    @State private var keys = KeySequencer()
    @State private var conflictPrompt = ConflictPrompt()
    @State private var menuChoices = TaskMenuChoices()
    @FocusState private var searchFocused: Bool
    @Environment(\.preferences) private var preferences

    var body: some View {
        NavigationSplitView(columnVisibility: $actions.columns) {
            MacSidebar(services: services, actions: actions)
        } detail: {
            MacContent(services: services, actions: actions, navigation: navigation)
                // The undo pill floats over the content column only, 20pt above its bottom.
                .overlay(alignment: .bottom) { UndoToast(center: undoCenter) }
                // Sync progress, errors with Retry, conflicts to resolve and changes that could not sync, as on iOS.
                .safeAreaInset(edge: .top, spacing: 0) { SyncBanner(services: services, conflicts: conflictPrompt) }
                // The open task as a raised card over the content, at the window's right edge.
                .macFloatingInspector(services: services, actions: actions)
                .searchable(text: $actions.query, placement: .toolbar, prompt: "Search")
                .searchFocused($searchFocused)
                .toolbar { MacToolbar(actions: actions, services: services) }
        }
        // Esc closes the inspector first, then the card in the list.
        .onExitCommand {
            if actions.openTaskId != nil {
                actions.openTaskId = nil
            } else {
                withAnimation(.snappy(duration: 0.25)) { inlineTask.id = nil }
            }
        }
        .onChange(of: actions.searchRequest) { searchFocused = true }
        .task { await TimeTracker.shared.run(services) }
        .modifier(TimerFailureAlert())
        .background(HostWindowReader { keys.window = $0 })
        .onAppear { keys.install(actions: actions, services: services) }
        .onDisappear { keys.remove() }
        .focusedSceneValue(\.macActions, actions)
        // A new list starts clean: no pushed route from the old one, no task left open.
        .onChange(of: actions.selection) {
            actions.query = ""
            navigation.state.setPath([], for: .browse)
            actions.openTaskId = nil
            actions.selectedTaskId = nil
            inlineTask.id = nil
        }
        .environment(\.taskCloser, actions.closer)
        .environment(\.inlineTaskState, inlineTask)
        .environment(navigation)
        .environment(undoCenter)
        .environment(inbox)
        .environment(firstSync)
        .environment(menuChoices)
        .task { await firstSync.run(services) }
        // Every 30 s while the app is active; the task restarts (and reads at once) when it comes back.
        .task(id: scenePhase) {
            if scenePhase == .active { undoCenter.pickUpPending() }
            if scenePhase == .active && !isLinkShare { await inbox.poll(services) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .criaPendingUndo)) { _ in undoCenter.pickUpPending() }
        .task { await menuChoices.follow(services.store) }
        // File > Ramble to Tasks… is enabled once on-device AI is known to be available.
        .task { await AIStatus.shared.refresh() }
        .task {
            undoCenter.attach(services)
            actions.services = services
            actions.undo = undoCenter
        }
        // A conflicted change holds up the outbox until it is resolved, so the sheet opens as on iOS.
        .task { await conflictPrompt.run(store: services.store) }
        .task {
            // The home view from Settings > Customise first, so a link that opened the window still wins.
            actions.selection = MacSelection(home: preferences.custom.homeView)
            openPendingURL()
        }
        .onReceive(NotificationCenter.default.publisher(for: .criaQuickAdd)) { _ in actions.newTask() }
        // The inspector's breadcrumb opens the task's project.
        .modifier(MacOpenProjectHandler(actions: actions))
        .task(id: actions.syncRequest) {
            if actions.syncRequest > 0 { await services.refresh() }
        }
        .task(id: actions.fullSyncRequest) {
            if actions.fullSyncRequest > 0 { await services.fullRefresh() }
        }
        .onChange(of: pendingURL) { openPendingURL() }
        // Quick add is a floating panel, not a sheet: it floats above other apps for the global hotkey too.
        .onChange(of: actions.addRequest?.id) {
            guard let request = actions.addRequest else { return }
            actions.addRequest = nil
            QuickAddPanel.shared.show(services: services, contextProjectId: contextProject, initialLine: request.title)
        }
        .sheet(isPresented: $actions.creatingProject) {
            ProjectEditorSheet(services: services, target: .create, projects: (try? services.store.projects()) ?? [])
        }
        // The palette and shortcuts as floating panels; Ramble and From photo from the menu or palette.
        .modifier(MacOverlays(services: services, actions: actions))
        .modifier(MacSidebarSheets(services: services, sheets: actions.sidebar))
        .sheet(
            isPresented: $conflictPrompt.isPresented,
            onDismiss: { conflictPrompt.sheetDismissed() },
            content: { ConflictSheet(services: services, prompt: conflictPrompt).macSheetFrame() }
        )
    }

    private func openPendingURL() {
        guard let url = pendingURL else { return }
        pendingURL = nil
        actions.open(url, services: services)
    }

    /// New tasks go to the project on screen.
    private var contextProject: String? {
        if case .project(let id)? = actions.selection { return id }
        return nil
    }
}

/// The list for the sidebar selection. Its own view reading only the selection, so opening or closing a task (which
/// updates the shell) does not rebuild the screen and every row in it.
private struct MacContent: View {
    let services: AppServices
    let actions: MacActions
    let navigation: NavigationModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The screen is rebuilt per selection (the `id`) and fades in over 120ms rather than cutting. A fade-in only,
        // not a crossfade: two screens at once would put two sets of toolbar items up for the length of the fade.
        stack
            .modifier(MacFadeIn(enabled: !reduceMotion))
            .id(actions.selection)
    }

    private var stack: some View {
        NavigationStack(path: navigation.pathBinding(for: .browse)) {
            root
                .criaCanvas()
                .navigationDestination(for: Route.self) { MacRouteDestination(route: $0, services: services).criaCanvas() }
        }
        .environment(\.taskOpener, actions.opener)
        .environment(\.openTaskState, actions.panel)
        .environment(\.macSidebarActions, actions.sidebar)
        .modifier(MacListColumn(isCapped: !isProject))
    }

    private var isProject: Bool {
        if case .project? = actions.selection { return true }
        return false
    }

    /// Its own view, so only it reads the search text: a keystroke re-evaluates this switch, not the stack around it.
    private var root: some View {
        MacContentRoot(services: services, actions: actions)
    }
}

/// Brings a view from half to full opacity when it first appears.
private struct MacFadeIn: ViewModifier {
    let enabled: Bool
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            // From half, not zero, so the seeded content is readable on the first frame.
            .opacity(shown || !enabled ? 1 : 0.5)
            .onAppear {
                guard enabled else { return }
                withAnimation(.easeOut(duration: 0.12)) { shown = true }
            }
    }
}

/// Search results while the toolbar field has text, else the screen for the selection.
private struct MacContentRoot: View {
    let services: AppServices
    let actions: MacActions

    var body: some View {
        if actions.selection == .search || !actions.query.trimmingCharacters(in: .whitespaces).isEmpty {
            SearchScreen(services: services, query: actions.query)
        } else {
            MacSelectionScreen(services: services, selection: actions.selection ?? .today)
        }
    }
}

/// The screen for a sidebar selection. Built from the selection alone, so search typing never re-evaluates it.
private struct MacSelectionScreen: View {
    let services: AppServices
    let selection: MacSelection

    var body: some View {
        switch selection {
        case .inbox:
            // The default project's own page, so Inbox has its views (List, Board, Table, Gantt) and project menu.
            if let localId = services.rememberedDefaultProjectLocalId() {
                let title = (try? services.store.project(localId: localId))?.title ?? "Inbox"
                ProjectScreen(services: services, projectLocalId: localId, title: title)
            } else {
                InboxScreen(services: services)
            }
        case .today: SmartViewScreen(services: services, view: .today, title: "Today")
        case .upcoming: SmartViewScreen(services: services, view: .upcoming, title: "Upcoming")
        case .favorites: TaskListView(services: services, source: .favorites, title: "Favourites")
        case .unread: TaskListView(services: services, source: .unread, title: "Unread")
        case .search: SearchScreen(services: services, query: "")
        case .project(let localId):
            let title = (try? services.store.project(localId: localId))?.title ?? "Project"
            ProjectScreen(services: services, projectLocalId: localId, title: title)
        case .savedFilter(let serverId): SavedFilterScreen(services: services, serverId: serverId)
        case .label(let localId):
            let title = (try? services.store.labels())?.first { $0.localId == localId }?.title ?? "Label"
            TaskListView(services: services, source: .label(localId), title: title)
        }
    }
}

private extension View {
    /// The Mac content surface behind the list screens, in place of the system's white or grey. Only here: the
    /// inspector has its own and sheets keep the system look.
    func criaCanvas() -> some View {
        scrollContentBackground(.hidden).background(MacTheme.window)
    }
}

/// The open task in the inspector column. Its own view, so the detail is built when the open task changes and not on
/// every shell update.
struct MacTaskInspector: View {
    let services: AppServices
    let actions: MacActions

    var body: some View {
        if let id = actions.openTaskId {
            NavigationStack {
                TaskDetailView(services: services, taskLocalId: id).id(id)
                    .dropDestination(for: URL.self) { urls, _ in attach(urls, to: id) }
            }
            .environment(\.taskOpener, actions.opener)
            // Subtask rows in the inspector open there, not as cards inside it.
            .environment(\.inlineTaskState, nil)
            .scrollContentBackground(.hidden)
            .background(MacTheme.inspector)
        }
    }

    /// Files dropped on a task's detail are queued as attachments, as the iOS Add file does.
    private func attach(_ urls: [URL], to taskLocalId: String) -> Bool {
        var queued = false
        for url in urls where url.isFileURL {
            guard let data = try? Data(contentsOf: url) else {
                actions.sidebar.failureTitle = "Could not attach"
                actions.sidebar.failure = "Cria could not read \u{201C}\(url.lastPathComponent)\u{201D}. Folders cannot be attached."
                continue
            }
            let mime = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            do {
                _ = try services.attachFile(taskLocalId: taskLocalId, fileName: url.lastPathComponent, mime: mime, data: data)
                queued = true
            } catch {
                actions.sidebar.fail("Could not attach", error)
            }
        }
        return queued
    }
}

/// Screens pushed from a list: a copy of the iOS `RouteDestination`, which lives in the excluded iOS shell.
struct MacRouteDestination: View {
    let route: Route
    let services: AppServices

    var body: some View {
        switch route {
        case .project(let localId):
            let title = (try? services.store.project(localId: localId))?.title ?? "Project"
            ProjectScreen(services: services, projectLocalId: localId, title: title)
        case .favorites:
            TaskListView(services: services, source: .favorites, title: "Favourites")
        case .unread:
            TaskListView(services: services, source: .unread, title: "Unread")
        case .label(let localId):
            let title = (try? services.store.labels())?.first { $0.localId == localId }?.title ?? "Label"
            TaskListView(services: services, source: .label(localId), title: title)
        case .task(let localId):
            TaskDetailView(services: services, taskLocalId: localId)
        case .inbox:
            InboxScreen(services: services)
        case .savedFilter(let serverId):
            SavedFilterScreen(services: services, serverId: serverId)
        }
    }
}
