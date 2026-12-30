import CriaKit
import SwiftUI

struct BrowseData: Equatable, Sendable {
    var projects: [ProjectRecord] = []
    var openCounts: [String: Int] = [:]
    /// Each project's share of tasks done, for the progress pie in its dot.
    var progress: [String: Double] = [:]
    var favouriteCount = 0
    var unreadCount = 0
    var savedFilters: [SavedFilterRecord] = []
    var labels: [LabelRecord] = []
    var labelCounts: [String: Int] = [:]
    /// The default project when it is called Inbox and has no sub-projects: the Inbox row then stands for it, so it
    /// is not listed a second time under Projects.
    var inbox: ProjectRecord?
}

/// Browse tab: Favourites, then the project tree with colours, task counts, create and edit.
struct BrowseView: View {
    let services: AppServices
    @State var live: LiveValue<BrowseData>
    @State private var editor: ProjectEditorTarget?
    @State private var pendingDelete: ProjectRecord?
    @State private var sharing: ProjectShareTarget?
    @State private var infoTarget: ProjectShareTarget?
    /// Title of the project being duplicated, while the server is copying it.
    @State private var duplicatingTitle: String?
    @State private var failure: String?
    @State private var failureTitle = "Could not delete"
    /// Counts completed deletes (project, label, filter), for the warning haptic.
    @State private var deletions = 0
    @State private var pendingFilterDelete: SavedFilterRecord?
    @State private var showRamble = false
    @State private var showPhoto = false
    /// Active while reordering projects: the rows show drag handles and Done leaves it.
    @State private var editMode: EditMode = .inactive
    private var aiStatus: AIStatus { AIStatus.shared }
    @State var filterEditor: FilterEditorTarget?
    @State private var labelEditor: LabelEditTarget?
    @State private var pendingLabelDelete: LabelDeleteTarget?
    @AppStorage("cria.projectTree.collapsed") private var collapsedJSON = "[]"
    /// A share link has no account: no sharing or saved filters, which the server would refuse.
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false

    init(services: AppServices) {
        self.services = services
        let store = services.store
        _live = State(initialValue: LiveValue(initial: BrowseData()) {
            observeStore(store, kinds: [.projects, .tasks, .savedFilters, .labels]) { reading in
                let projects = ProjectTree.visible(try reading.projects())
                let inboxId = services.rememberedDefaultProjectLocalId()
                let inbox = projects.first {
                    $0.localId == inboxId && $0.title.caseInsensitiveCompare("Inbox") == .orderedSame
                }
                let hasChildren = projects.contains { $0.parentLocalId == inboxId }
                return BrowseData(
                    projects: projects,
                    openCounts: try reading.openTaskCounts(),
                    progress: try reading.taskCountsByProject().compactMapValues(\.fractionDone),
                    favouriteCount: try reading.favouriteTaskCount(),
                    unreadCount: try reading.unreadTaskCount(),
                    savedFilters: try reading.savedFilters(),
                    labels: try reading.labels(),
                    labelCounts: try reading.openTaskCountsByLabel(),
                    inbox: hasChildren ? nil : inbox
                )
            }
        })
    }

    /// Saved filters live on the server only, so deleting one needs the network; say so when it fails.
    private func deleteFilter(_ filter: SavedFilterRecord) async {
        do {
            try await services.deleteSavedFilter(serverId: filter.serverId)
            deletions += 1
        } catch {
            fail("Could not delete", error)
        }
    }

    private func fail(_ title: String, _ error: any Error) {
        failureTitle = title
        failure = ErrorMessage.text(for: error)
    }

    private var collapsed: Set<String> { ProjectTree.decodeCollapsed(collapsedJSON) }

    private func toggle(_ localId: String) {
        collapsedJSON = ProjectTree.encodeCollapsed(ProjectTree.toggled(localId, in: collapsed))
    }

    var body: some View {
        List {
            Section {
                inboxRow
                NavigationLink(value: Route.favorites) {
                    Label { Text("Favourites") } icon: { Image(systemName: "star.fill").foregroundStyle(Color(.marigold500)) }
                        .badge(live.value.favouriteCount)
                }
                // Link shares have no unread state.
                if !isLinkShare {
                    NavigationLink(value: Route.unread) {
                        Label { Text("Unread") } icon: { Image(systemName: "bubble.left").foregroundStyle(Color(.primary)) }
                            .badge(live.value.unreadCount)
                    }
                }
            }
            filtersSection
            projectsSection
            labelsSection
        }
            .criaSurface()
        .navigationTitle("Browse")
        .quickAdd(services: services)
        .refreshable { await services.refresh() }
        .environment(\.editMode, $editMode)
        .toolbar {
            if editMode.isEditing {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { editMode = .inactive } }
            } else {
                ToolbarItem(placement: .topBarTrailing) { addMenu }
            }
        }
        .sheet(item: $filterEditor) { target in
            FilterEditorSheet(services: services, existing: target.record)
        }
        .sheet(item: $labelEditor) { target in
            LabelEditorSheet(services: services, label: target.label)
        }
        .task { await aiStatus.refresh() }
        .sensoryFeedback(.warning, trigger: deletions)
        .errorHaptic(failure)
        .failureAlert(failureTitle, message: $failure)
        .sheet(isPresented: $showRamble) { RambleSheet(services: services) }
        .sheet(isPresented: $showPhoto) { ShoppingPhotoSheet(services: services) }
        .sheet(item: $sharing) { target in
            ProjectSharingSheet(services: services, project: target.project)
        }
        .sheet(item: $infoTarget) { target in
            ProjectInfoSheet(services: services, projectLocalId: target.project.localId)
        }
        .overlay {
            if let duplicatingTitle {
                ProgressView("Duplicating \(duplicatingTitle)…")
                    .padding(20)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            }
        }
        .sheet(item: $editor) { target in
            ProjectEditorSheet(services: services, target: target, projects: live.value.projects)
        }
        // Alerts, not confirmation dialogs: on iOS 26 those are popovers, anchored away from the swiped row.
        .alert(
            "Delete project and its tasks?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            presenting: pendingDelete
        ) { project in
            Button("Delete", role: .destructive) {
                do {
                    try services.store.deleteProject(localId: project.localId)
                    deletions += 1
                } catch {
                    fail("Could not delete", error)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { project in
            Text(project.title)
        }
        .alert(
            "Delete filter?",
            isPresented: Binding(get: { pendingFilterDelete != nil }, set: { if !$0 { pendingFilterDelete = nil } }),
            presenting: pendingFilterDelete
        ) { filter in
            Button("Delete", role: .destructive) { Task { await deleteFilter(filter) } }
            Button("Cancel", role: .cancel) {}
        } message: { filter in
            Text(filter.title)
        }
        .alert(
            "Delete label?",
            isPresented: Binding(get: { pendingLabelDelete != nil }, set: { if !$0 { pendingLabelDelete = nil } }),
            presenting: pendingLabelDelete
        ) { target in
            Button("Delete", role: .destructive) { deleteLabel(target.label) }
            Button("Cancel", role: .cancel) {}
        } message: { target in
            Text(target.message)
        }
        .task { await live.run() }
    }
}

extension BrowseView {
    /// The + menu. Reordering projects is here too: the drag handles only show while editing.
    var addMenu: some View {
        Menu("Add", systemImage: "plus") {
            Button("New project", systemImage: "folder.badge.plus") { editor = .create }
            if !isLinkShare {
                Button("New filter", systemImage: "line.3.horizontal.decrease.circle") {
                    filterEditor = FilterEditorTarget(record: nil)
                }
            }
            Divider()
            Button("List from photo", systemImage: "camera.viewfinder") { showPhoto = true }
            if aiStatus.isOfferable {
                Button("Ramble to tasks", systemImage: "mic") { showRamble = true }
                    .disabled(aiStatus.notReadyMessage != nil)
            }
            Divider()
            Button("Reorder projects", systemImage: "arrow.up.arrow.down") { editMode = .active }
        }
    }

    /// A link share has no default project, so it keeps the plain row.
    @ViewBuilder var inboxRow: some View {
        if let inbox = live.value.inbox, !isLinkShare {
            NavigationLink(value: Route.project(inbox.localId)) {
                inboxLabel.badge(live.value.openCounts[inbox.localId] ?? 0)
            }
            .contextMenu { projectMenu(inbox) }
        } else {
            NavigationLink(value: Route.inbox) { inboxLabel }
        }
    }

    private var inboxLabel: some View {
        Label { Text("Inbox") } icon: { Image(systemName: "tray").foregroundStyle(Color(.sky500)) }
    }

    @ViewBuilder var projectsSection: some View {
        Section("Projects") {
            let listed = live.value.projects.filter { isLinkShare || $0.localId != live.value.inbox?.localId }
            let rows = ProjectTree.rows(listed, collapsed: collapsed)
            ForEach(rows, id: \.project.localId) { row in
                ProjectRowView(
                    row: row,
                    openCount: live.value.openCounts[row.project.localId] ?? 0,
                    progress: live.value.progress[row.project.localId],
                    onToggle: { toggle(row.project.localId) }
                )
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    // Not `.destructive`: that role animates the row away even when the confirmation is cancelled.
                    Button("Delete") { pendingDelete = row.project }.tint(Color(.destructive))
                    Button("Edit") { editor = .edit(row.project) }.tint(Color(.sky500))
                    if !isLinkShare {
                        Button("Share") { sharing = ProjectShareTarget(project: row.project) }.tint(Color(.primary))
                    }
                }
                .contextMenu { projectMenu(row.project) }
                .swipeActions(edge: .leading) {
                    Button(row.project.isFavorite ? "Remove from Favourites" : "Add to Favourites", systemImage: "star") {
                        do {
                            try services.store.setProjectFavorite(localId: row.project.localId, isFavorite: !row.project.isFavorite)
                        } catch {
                            fail("Could not save", error)
                        }
                    }
                    .tint(Color(.marigold500))
                }
            }
            .onMove { source, destination in moveProject(in: rows, from: source, to: destination) }
            NavigationLink {
                ArchivedProjectsView(services: services)
            } label: {
                Label { Text("Archived projects") } icon: { Image(systemName: "archivebox").foregroundStyle(Color(.mutedForeground)) }
            }
        }
    }

    /// Dragging reorders a project among its siblings (the Mac sidebar's rule); the new order is saved like any edit.
    func moveProject(in rows: [ProjectTreeRow], from source: IndexSet, to destination: Int) {
        guard let from = source.first,
              let change = ProjectTree.reorderedSiblings(in: rows, from: from, to: destination) else { return }
        do {
            try services.store.reorderProjects(change.order, moved: change.moved)
        } catch {
            fail("Could not reorder project", error)
        }
    }

    /// The project's long-press menu. Duplicate calls the server directly, so it is not offered to a share link.
    @ViewBuilder func projectMenu(_ project: ProjectRecord) -> some View {
        Button("Info", systemImage: "info.circle") { infoTarget = ProjectShareTarget(project: project) }
        Button("Edit", systemImage: "pencil") { editor = .edit(project) }
        Button("New sub-project", systemImage: "folder.badge.plus") { editor = .createChild(parent: project.localId) }
        if !isLinkShare {
            Button("Share", systemImage: "person.badge.plus") { sharing = ProjectShareTarget(project: project) }
            Button("Duplicate", systemImage: "plus.square.on.square") { Task { await duplicate(project) } }
        }
    }

    /// Online only. The server copies the project, then a pull brings the copy in.
    func duplicate(_ project: ProjectRecord) async {
        duplicatingTitle = project.title
        defer { duplicatingTitle = nil }
        do {
            try await services.duplicateProject(localId: project.localId)
        } catch {
            failureTitle = "Could not duplicate"
            failure = ProjectDuplicate.failureMessage(error)
        }
    }

    /// Labels, styled like projects: colour dot, title, open count.
    @ViewBuilder var labelsSection: some View {
        if !live.value.labels.isEmpty {
            Section("Labels") {
                ForEach(live.value.labels, id: \.localId) { label in
                    NavigationLink(value: Route.label(label.localId)) {
                        HStack(spacing: 8) {
                            Label {
                                Text(label.title).font(Theme.rowTitle)
                            } icon: {
                                Image(systemName: "tag.fill")
                                    .font(.footnote)
                                    .foregroundStyle(Color(hexString: label.hexColor) ?? Color(.mutedForeground))
                                    .accessibilityHidden(true)
                            }
                            Spacer(minLength: 0)
                            if let count = live.value.labelCounts[label.localId], count > 0 {
                                Text("\(count)").font(Theme.rowTitle).foregroundStyle(Color(.mutedForeground))
                            }
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        // Not `.destructive`: that role animates the row away even when the confirmation is cancelled.
                        Button("Delete") { askToDelete(label) }.tint(Color(.destructive))
                        Button("Edit") { labelEditor = LabelEditTarget(label: label) }.tint(Color(.sky500))
                    }
                    .contextMenu {
                        Button("Edit", systemImage: "pencil") { labelEditor = LabelEditTarget(label: label) }
                        Button("Delete", systemImage: "trash", role: .destructive) { askToDelete(label) }
                    }
                }
            }
        }
    }

    /// Labels have no undo, so the confirmation says how many tasks lose it (open and done).
    func askToDelete(_ label: LabelRecord) {
        let count = (try? services.store.taskCount(forLabel: label.localId)) ?? live.value.labelCounts[label.localId] ?? 0
        pendingLabelDelete = LabelDeleteTarget(label: label, taskCount: count)
    }

    func deleteLabel(_ label: LabelRecord) {
        do {
            try services.store.deleteLabel(localId: label.localId)
            deletions += 1
        } catch {
            fail("Could not delete", error)
        }
    }

    @ViewBuilder var filtersSection: some View {
        if !live.value.savedFilters.isEmpty {
            Section("Filters") {
                ForEach(live.value.savedFilters, id: \.serverId) { filter in
                    NavigationLink(value: Route.savedFilter(filter.serverId)) {
                        Label { Text(filter.title) } icon: {
                            Image(systemName: "line.3.horizontal.decrease.circle").foregroundStyle(Color(.primary))
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button("Delete") { pendingFilterDelete = filter }.tint(Color(.destructive))
                        Button("Edit") { filterEditor = FilterEditorTarget(record: filter) }.tint(Color(.info))
                    }
                }
            }
        }
    }
}
