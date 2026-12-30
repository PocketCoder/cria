import CriaKit
import SwiftUI

struct MacSidebarData: Equatable, Sendable {
    /// Visible projects by parent (nil = roots), built once per read rather than twice per project per render.
    var children: [String?: [ProjectRecord]] = [:]
    var favourites: [ProjectRecord] = []
    var filters: [SavedFilterRecord] = []
    var labels: [LabelRecord] = []
    /// The default project, which the Inbox row stands for: its menu and drops are on that row.
    var inbox: ProjectRecord?
}

/// The sidebar from the macOS design: Inbox, Today and Upcoming, then collapsible Favourites, Projects, Filters and Labels,
/// with sync status and Settings in the footer. Search is the toolbar's field, not a row. Icons are grey and take the
/// accent colour only on the selected row; projects show a progress pie or their custom icon in their muted colour. Counts
/// show on the right when Settings > General > Show task counts is on. The system draws the glass on macOS 26; no
/// background.
struct MacSidebar: View {
    let services: AppServices
    let actions: MacActions
    /// The tree, filters and labels: re-read only when those change, not on every task edit.
    @State private var live: LiveValue<MacSidebarData>
    /// The Inbox and Today counts, on task changes.
    @State private var counts: LiveValue<TabCounts>
    /// Each project's share of tasks done, for the progress pies in its ring.
    @State private var progress: LiveValue<[String: Double]>
    @Environment(\.preferences) private var preferences
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false
    @AppStorage("mac.sidebar.favourites") private var showFavourites = true
    /// Settings > General > Show favourite projects.
    @AppStorage(MacPrefs.showFavourites) private var showFavouriteProjects = true
    @AppStorage("mac.sidebar.projects") private var showProjects = true
    @AppStorage("mac.sidebar.filters") private var showFilters = true
    @AppStorage("mac.sidebar.labels") private var showLabels = true
    @State private var showingArchived = false
    /// The project last clicked in the Projects list. A favourite is listed twice, and only one row is highlighted:
    /// that one, else the Favourites one.
    @State private var clickedInProjects: MacSelection?

    private var sheets: MacSidebarActions { actions.sidebar }

    init(services: AppServices, actions: MacActions) {
        self.services = services
        self.actions = actions
        let store = services.store
        _live = State(initialValue: LiveValue(initial: MacSidebarData()) {
            observeStore(store, kinds: [.projects, .savedFilters, .labels]) { (reading: CriaStore) throws -> MacSidebarData in
                let visible = ProjectTree.visible(try reading.projects())
                var children = ProjectTree.childIndex(visible)
                // The default project is the Inbox row at the top (which opens its project page, menu and drops
                // included); listing it again under Projects showed it twice. Kept when it has sub-projects, which
                // have no other place in the tree.
                let inboxId = services.rememberedDefaultProjectLocalId()
                if let inboxId, children[inboxId]?.isEmpty ?? true {
                    children[nil] = children[nil]?.filter { $0.localId != inboxId }
                }
                return MacSidebarData(
                    children: children,
                    favourites: visible.filter(\.isFavorite),
                    filters: try reading.savedFilters(),
                    labels: try reading.labels(),
                    inbox: visible.first { $0.localId == inboxId }
                )
            }
        })
        _counts = State(initialValue: LiveValue(initial: TabCounts()) {
            observeStore(store, kinds: [.tasks, .projects]) { (reading: CriaStore) throws -> TabCounts in
                let today = try reading.smartGroups(.today).reduce(0) { $0 + $1.items.count }
                // A plain count, without the row data (labels, summaries) a list read builds.
                let inbox = try services.rememberedDefaultProjectLocalId().map {
                    try reading.tasks(matching: TaskQuery(projectLocalId: $0, includeDone: false)).count
                } ?? 0
                return TabCounts(today: today, inbox: inbox, unread: try reading.unreadTaskCount())
            }
        })
        _progress = State(initialValue: LiveValue(initial: [:]) {
            observeStore(store, kinds: [.tasks, .projects]) { (reading: CriaStore) throws -> [String: Double] in
                try reading.taskCountsByProject().compactMapValues(\.fractionDone)
            }
        })
    }

    var body: some View {
        // No `List(selection:)`: the system's selection highlight is a different shape from the hover one, so each row
        // draws both itself (`macSidebarRow`) and a click selects through `macSidebarSelect`.
        List {
            inboxRow
            row(.today, .today, count: counts.value.today)
            row(.upcoming, .upcoming)
            if !isLinkShare {
                unreadRow
            }
            // Collapsed by the heading's own chevron rather than `Section(isExpanded:)`, whose system chevron shows
            // only on hover.
            Section {
                if showFavourites {
                    Label("Favourite tasks", systemImage: "star")
                        .macSidebarRow(.favorites)
                        .tag(MacSelection.favorites)
                    if showFavouriteProjects {
                        ForEach(live.value.favourites, id: \.localId) { project in
                            MacProjectLabel(project: project, services: services, sheets: sheets)
                        }
                        .environment(\.macSidebarSelection, clickedInProjects == actions.selection ? nil : actions.selection)
                        .environment(\.macSidebarSelect, {
                            clickedInProjects = nil
                            actions.selection = $0
                        })
                    }
                }
            } header: {
                MacSidebarHeader(title: "Favourites", isExpanded: $showFavourites)
            }
            Section {
                if showProjects {
                    MacProjectBranch(parent: nil, children: live.value.children, services: services, sheets: sheets)
                        .environment(\.macSidebarSelection, highlightedInProjects)
                        .environment(\.macSidebarSelect, {
                            clickedInProjects = $0
                            actions.selection = $0
                        })
                    Button { showingArchived = true } label: {
                        Label("Archived projects", systemImage: "archivebox")
                    }
                    .buttonStyle(.plain)
                    .macPointer()
                    .macSidebarRow(nil)
                }
            } header: {
                MacSidebarHeader(title: "Projects", isExpanded: $showProjects, addHelp: "New project") {
                    actions.creatingProject = true
                }
            }
            // Shown when empty too, so its + is where a first filter is made. A share link has no saved filters.
            if !isLinkShare {
                Section {
                    if showFilters { filterRows }
                } header: {
                    MacSidebarHeader(title: "Filters", isExpanded: $showFilters, addHelp: "New saved filter") { sheets.newFilter() }
                }
            }
            Section {
                if showLabels { labelRows }
            } header: {
                MacSidebarHeader(title: "Labels", isExpanded: $showLabels, addHelp: "Manage labels") { sheets.showingLabels = true }
            }
        }
        .tint(MacTheme.label2)
        .environment(\.macProjectProgress, progress.value)
        .scrollContentBackground(.hidden)
        .background(MacTheme.sidebar)
        .environment(\.macSidebarSelection, actions.selection)
        .environment(\.macSidebarSelect, { actions.selection = $0 })
        .navigationSplitViewColumnWidth(min: 200, ideal: 244)
        .task { await live.run() }
        .task { await counts.run() }
        .task { await progress.run() }
        .safeAreaInset(edge: .bottom, spacing: 0) { MacSidebarFooter(store: services.store) }
        .sheet(isPresented: $showingArchived) {
            NavigationStack {
                ArchivedProjectsView(services: services) { project in
                    actions.selection = .project(project.localId)
                    showingArchived = false
                }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { showingArchived = false } }
                }
            }
            .macSheetFrame()
        }
    }

    /// The selection as the Projects list shows it: nothing while the Favourites row for it has the highlight.
    private var highlightedInProjects: MacSelection? {
        let selection = actions.selection
        guard showFavourites, showFavouriteProjects, clickedInProjects != selection,
              live.value.favourites.contains(where: { .project($0.localId) == selection }) else { return selection }
        return nil
    }

    @ViewBuilder private var filterRows: some View {
        ForEach(live.value.filters, id: \.serverId) { filter in
            Label(filter.title, systemImage: "line.3.horizontal.decrease")
                .macSidebarRow(.savedFilter(filter.serverId))
                .tag(MacSelection.savedFilter(filter.serverId))
                .contextMenu {
                    Button("Edit…", systemImage: "pencil") { sheets.filterEditor = FilterEditorTarget(record: filter) }
                    Button("Delete…", systemImage: "trash", role: .destructive) { sheets.pendingFilterDelete = filter }
                }
        }
    }

    @ViewBuilder private var labelRows: some View {
        ForEach(live.value.labels, id: \.localId) { label in
            Label {
                Text(label.title)
            } icon: {
                Image(systemName: "tag")
                    .font(.system(size: 11))
                    .foregroundStyle(MacTheme.projectColour(hex: label.hexColor))
            }
            .macSidebarRow(.label(label.localId))
            .tag(MacSelection.label(label.localId))
            .contextMenu {
                Button("Edit…", systemImage: "pencil") { sheets.labelEditor = LabelEditTarget(label: label) }
                Button("Delete…", systemImage: "trash", role: .destructive) {
                    sheets.askToDelete(label, services: services)
                }
            }
        }
    }

    /// Inbox opens the default project's page; right-click gives that project's menu, and tasks drop on it.
    @ViewBuilder private var inboxRow: some View {
        if let inbox = live.value.inbox {
            row(.inbox, .inbox, count: counts.value.inbox)
                .contextMenu { MacProjectMenu(project: inbox, services: services, sheets: sheets) }
                .modifier(MacProjectDropTarget(project: inbox, services: services))
        } else {
            row(.inbox, .inbox, count: counts.value.inbox)
        }
    }

    /// Tasks with comments not read yet. Its count always shows: it is news, not a backlog.
    private var unreadRow: some View {
        HStack {
            Label("Unread", systemImage: "bubble.left")
            Spacer()
            if counts.value.unread > 0 {
                Text("\(counts.value.unread)").font(.system(size: 12)).foregroundStyle(MacTheme.label2).monospacedDigit()
            }
        }
        .macSidebarRow(.unread)
        .tag(MacSelection.unread)
    }

    private func row(_ tab: AppTab, _ destination: MacSelection, count: Int = 0) -> some View {
        HStack {
            Label(tab.title, systemImage: tab.symbol)
            Spacer()
            if preferences.custom.showTaskCount, count > 0 {
                Text("\(count)").font(.system(size: 12)).foregroundStyle(MacTheme.label2).monospacedDigit()
            }
        }
        .macSidebarRow(destination)
        .tag(destination)
    }
}

/// One level of the project tree; parents with sub-projects expand with a disclosure triangle. Rows drag to reorder
/// among their siblings, and right-click for Browse's project actions.
struct MacProjectBranch: View {
    let parent: String?
    let children: [String?: [ProjectRecord]]
    let services: AppServices
    let sheets: MacSidebarActions

    var body: some View {
        let siblings = children[parent] ?? []
        ForEach(siblings, id: \.localId) { project in
            if children[project.localId]?.isEmpty ?? true {
                label(project)
            } else {
                DisclosureGroup {
                    MacProjectBranch(parent: project.localId, children: children, services: services, sheets: sheets)
                } label: {
                    label(project)
                }
            }
        }
        .onMove { source, destination in sheets.move(siblings, from: source, to: destination, services: services) }
    }

    private func label(_ project: ProjectRecord) -> some View {
        MacProjectLabel(project: project, services: services, sheets: sheets)
    }
}

/// A project row: its ring or custom icon in its muted colour, title and the project actions on right-click. Tasks
/// dropped on it move there (`MacProjectDropTarget`).
struct MacProjectLabel: View {
    let project: ProjectRecord
    let services: AppServices
    let sheets: MacSidebarActions
    /// Reads the project's list while the pointer rests on the row, so the click finds it ready.
    @State private var warming: Task<Void, Never>?
    @Environment(\.macProjectProgress) private var progressByProject

    var body: some View {
        Label {
            Text(project.title)
        } icon: {
            MacProjectGlyph(project: project, progress: progressByProject[project.localId])
        }
        .macSidebarRow(.project(project.localId))
        .tag(MacSelection.project(project.localId))
        // On the row itself, not the disclosure group, so a sub-project's menu is its own.
        .contextMenu { MacProjectMenu(project: project, services: services, sheets: sheets) }
        .modifier(MacProjectDropTarget(project: project, services: services))
        .onHover { inside in
            warming?.cancel()
            guard inside else { return }
            let services = services, id = project.localId
            warming = Task {
                try? await Task.sleep(for: .milliseconds(150))
                guard !Task.isCancelled else { return }
                await ProjectListCache.warm(services: services, projectLocalId: id)
            }
        }
    }
}

/// A sidebar row a task dragged from a list drops on to move it to `project`, with a 22% tint and a 1.5pt accent
/// ring while it is over the row. On project rows and the Inbox row.
struct MacProjectDropTarget: ViewModifier {
    let project: ProjectRecord
    let services: AppServices
    @State private var isTargeted = false
    @Environment(UndoCenter.self) private var undo: UndoCenter?

    func body(content: Content) -> some View {
        content
            .background {
                if isTargeted {
                    RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                        .fill(Color(.primary).opacity(0.22))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                                .strokeBorder(Color(.primary), lineWidth: 1.5)
                        )
                        .padding(.horizontal, -8)
                        .padding(.vertical, -7.5)
                }
            }
            .dropDestination(for: String.self) { items, _ in
                moveTasks(items.compactMap(KanbanPayload.taskId(from:)))
            } isTargeted: { isTargeted = $0 }
    }

    /// Moves each dropped task here, as the inspector's Move to project does. Tasks already here are left alone. The
    /// writes run off the main thread, so a sync holding the database cannot stall the drop; Undo is offered after.
    private func moveTasks(_ ids: [String]) -> Bool {
        let store = services.store
        let target = project.localId
        // A read never waits for a write: whether the drop moves anything.
        let found = (try? store.tasks(localIds: ids)) ?? [:]
        guard found.values.contains(where: { $0.projectLocalId != target }) else { return false }
        let center = undo
        Task {
            let result = await Task.detached(priority: .userInitiated) { store.bulkMove(ids, toProject: target) }.value
            center.record(result.undo)
        }
        return true
    }
}

/// Sync status and the Settings gear, under a hairline. Its own view on its own count, so the outbox filling and
/// draining redraws only this line.
private struct MacSidebarFooter: View {
    @State private var waiting: LiveValue<Int>

    init(store: CriaStore) {
        _waiting = State(initialValue: LiveValue(initial: 0) {
            observeStore(store, kinds: [.outbox]) { try $0.outboxCount() }
        })
    }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 6) {
                if waiting.value > 0 {
                    Label(Self.waitingText(waiting.value), systemImage: "icloud.slash")
                } else {
                    Label("Synced just now", systemImage: "checkmark.icloud")
                }
                Spacer(minLength: 4)
                SettingsLink { Image(systemName: "gearshape") }
                    .buttonStyle(.borderless)
                    .macPointer()
                    .help("Settings")
                    .accessibilityLabel("Settings")
            }
            .font(.system(size: 12))
            .foregroundStyle(MacTheme.label2)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(height: 40)
        }
        // Solid, or the rows scrolling under it show through its text.
        .background(MacTheme.sidebar)
        .task { await waiting.run() }
    }

    static func waitingText(_ count: Int) -> String {
        count == 1 ? "1 change waiting to sync" : "\(count) changes waiting to sync"
    }
}
