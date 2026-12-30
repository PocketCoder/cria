import CriaKit
import SwiftUI

/// Close, the more menu and Favourites for the open task. A toolbar group on iOS; in the Mac panel it sits in
/// `TaskPanelHeader`, because a SwiftUI `.toolbar` there lands in the one window toolbar, which re-tiled on every
/// task switch.
struct TaskDetailHeaderButtons: View {
    let services: AppServices
    let task: TaskRecord?
    let state: TaskDetailPresentation
    let onClose: (() -> Void)?
    let onDuplicate: () -> Void
    let onToggleStar: () -> Void
    /// Progress, colour and the start and end dates, at the top of the ••• menu.
    var fieldMenu: TaskFieldMenuActions?
    #if os(macOS)
    /// The ⋯ menu's other items: the task's labels, and done, date, delete as the detail runs them.
    var macMenu: TaskDetailMacMenuActions?
    #endif

    private var favouriteTitle: String { task?.isFavorite == true ? "Remove from Favourites" : "Add to Favourites" }

    var body: some View {
        #if os(macOS)
        // The inspector's order: star and ⋯ together in one glass group, then close.
        if let task {
            HStack(spacing: 0) {
                Button(favouriteTitle, systemImage: task.isFavorite ? "star.fill" : "star", action: onToggleStar)
                    .foregroundStyle(task.isFavorite ? Color(.primary) : MacTheme.label2)
                    .frame(width: 28, height: 28)
                TaskDetailMenu(
                    services: services, task: task, state: state, onDuplicate: onDuplicate, fieldMenu: fieldMenu, macMenu: macMenu
                )
                    .menuIndicator(.hidden)
                    .foregroundStyle(MacTheme.label2)
                    .frame(width: 28, height: 28)
            }
            .padding(.horizontal, 2)
            .modifier(HeaderGlass())
            if let onClose {
                Button("Close", systemImage: "xmark", action: onClose).help("Close (Esc)")
                    .foregroundStyle(MacTheme.label2)
                    .frame(width: 28, height: 28)
            }
        }
        #else
        if let task {
            if let onClose {
                Button("Close", systemImage: "xmark", action: onClose).help("Close (Esc)")
            }
            TaskDetailMenu(services: services, task: task, state: state, onDuplicate: onDuplicate, fieldMenu: fieldMenu)
            Button(favouriteTitle, systemImage: task.isFavorite ? "star.fill" : "star", action: onToggleStar)
                .tint(task.isFavorite ? Color(.warning) : nil)
        }
        #endif
    }
}

#if os(macOS)
/// The inspector's 52pt top bar: the project pop-up (colour dot, then "Parent › Project", which moves the task or
/// shows the project) and the task buttons.
struct TaskPanelHeader<Buttons: View>: View {
    let project: ProjectRecord?
    /// To name the parent project.
    let projects: [ProjectRecord]
    /// The projects the task can move to.
    let choices: [ProjectRecord]
    let onMove: (String) -> Void
    @ViewBuilder let buttons: Buttons

    var body: some View {
        HStack(spacing: 6) {
            Menu {
                Picker("Project", selection: Binding(get: { project?.localId ?? "" }, set: { onMove($0) })) {
                    ForEach(choices, id: \.localId) { Text($0.title).tag($0.localId) }
                }
                .pickerStyle(.inline)
                Divider()
                Button("Show Project", action: openProject).disabled(project == nil)
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(hexString: project?.hexColor) ?? Color(.mutedForeground))
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                    Text(breadcrumb).font(.system(size: 13)).foregroundStyle(MacTheme.label2).lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 10)).foregroundStyle(MacTheme.label3)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .macPointer()
            .help("Move to another project")
            .accessibilityLabel("Project, \(breadcrumb)")
            Spacer(minLength: 8)
            buttons.labelStyle(.iconOnly).buttonStyle(.borderless)
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background(MacTheme.inspector)
    }

    /// The Mac shell handles this (`MacOpenProjectHandler`) and shows the project.
    private func openProject() {
        guard let project else { return }
        NotificationCenter.default.post(name: .criaOpenProject, object: project.localId)
    }

    private var breadcrumb: String {
        guard let project else { return "Task" }
        guard let parentId = project.parentLocalId, let parent = projects.first(where: { $0.localId == parentId }) else {
            return project.title
        }
        return "\(parent.title) › \(project.title)"
    }
}

/// The star and ⋯ group's background: Liquid Glass on macOS 26, a material capsule before it.
private struct HeaderGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26, *) {
            content.glassEffect(.regular, in: Capsule())
        } else {
            content.background(.regularMaterial, in: Capsule())
        }
    }
}
#endif
