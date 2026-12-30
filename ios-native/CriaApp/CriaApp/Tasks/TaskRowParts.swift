import CriaKit
import Observation
import SwiftUI

/// The Mac row's hover and open-task highlight. A modifier with its own state, so hovering a row or opening a task
/// redraws this background, not the row it sits behind.
struct PanelRowHighlight: ViewModifier {
    let taskLocalId: String
    /// The Mac's subtask indent, outside the wash so a subtask's highlight starts at its own ring.
    var inset: CGFloat = 0
    @Environment(\.openTaskState) private var openTask
    @State private var hovering = false

    func body(content: Content) -> some View {
        #if os(macOS)
        // The macOS design's row: radius 10 (the row pads itself 8 by 12), selection tint and hover fill.
        content
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous).fill(fill))
            .animation(.easeOut(duration: 0.12), value: fill)
            .onHover { hovering = $0 }
            .padding(.leading, inset)
        #else
        content
            .padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: Theme.controlRadius).fill(fill))
            .onHover { hovering = $0 }
        #endif
    }

    private var isKeyboardFocus: Bool {
        openTask?.showsFocus == true && openTask?.focusedId == taskLocalId
    }

    private var fill: Color {
        #if os(macOS)
        if openTask?.id == taskLocalId { return MacTheme.selection }
        return hovering || isKeyboardFocus ? MacTheme.fill : .clear
        #else
        // The web row's open and hover washes: primary at 10%, foreground at 5%. The j/k focus reads as a hover.
        if openTask?.id == taskLocalId { return Color(.primary).opacity(0.10) }
        return hovering || isKeyboardFocus ? Color(.foreground).opacity(0.05) : .clear
        #endif
    }
}

#if os(macOS)
/// Every label and the visible projects, for the task menu's submenus. One per window, kept current by the shell
/// off the main thread, so building a row's menu reads nothing from the database.
@MainActor @Observable
final class TaskMenuChoices {
    var labels: [LabelRecord] = []
    var projects: [ProjectRecord] = []

    /// Follows the store until the calling task is cancelled.
    func follow(_ store: CriaStore) async {
        let stream = observeStore(store, kinds: [.labels, .projects]) { reading in
            (try reading.labels(), ProjectTree.visible(try reading.projects()))
        }
        for await (labels, projects) in stream {
            if labels != self.labels { self.labels = labels }
            if projects != self.projects { self.projects = projects }
        }
    }
}

/// The dot before a Mac row's project name, in the project's colour when the window's project list has it. Its own
/// view, so a change to the projects redraws the dot, not the row.
struct MacProjectDot: View {
    let projectLocalId: String
    @Environment(TaskMenuChoices.self) private var choices: TaskMenuChoices?

    var body: some View {
        let hex = choices?.projects.first { $0.localId == projectLocalId }?.hexColor ?? ""
        Circle()
            .fill(hex.isEmpty ? MacTheme.label3 : MacTheme.projectColour(hex: hex))
            .frame(width: 7, height: 7)
    }
}

/// The task menu's label submenu: every label, ticked when the task has it.
struct TaskRowLabelChoices: View {
    let services: AppServices
    let taskLocalId: String
    /// The task's own labels, as the row or the inspector already holds them.
    let labels: [LabelRecord]
    let onFailure: (String) -> Void
    @Environment(TaskMenuChoices.self) private var choices: TaskMenuChoices?
    @Environment(UndoCenter.self) private var undo: UndoCenter?

    var body: some View {
        ForEach(choices?.labels ?? [], id: \.localId) { label in
            let has = labels.contains { $0.localId == label.localId }
            Toggle(label.title, isOn: Binding(get: { has }, set: { _ in toggle(label) }))
        }
    }

    private func toggle(_ label: LabelRecord) {
        do {
            try undo.toggleLabel(services, taskLocalId: taskLocalId, labelLocalId: label.localId)
        } catch {
            onFailure(ErrorMessage.text(for: error))
        }
    }
}

/// The task menu's Move to submenu: the visible projects, the current one ticked.
struct TaskRowProjectChoices: View {
    let services: AppServices
    let task: TaskRecord
    let onFailure: (String) -> Void
    @Environment(TaskMenuChoices.self) private var choices: TaskMenuChoices?
    @Environment(UndoCenter.self) private var undo: UndoCenter?

    var body: some View {
        ForEach(choices?.projects ?? [], id: \.localId) { project in
            Toggle(project.title, isOn: Binding(get: { project.localId == task.projectLocalId }, set: { isOn in
                if isOn { move(to: project.localId) }
            }))
        }
    }

    private func move(to projectLocalId: String) {
        guard projectLocalId != task.projectLocalId else { return }
        var patch = TaskPatch()
        patch.projectLocalId = projectLocalId
        do {
            try undo.updateTask(services, localId: task.localId, patch: patch)
        } catch {
            onFailure(ErrorMessage.text(for: error))
        }
    }
}
#endif

#if os(macOS)
/// The card behind an expanded parent and its subtasks: a faint fill across the row, rounded on top at the parent
/// and at the bottom under the last subtask, so the parent and its subtasks read as one group. Drawn behind the row's
/// own content, not as the list row background, so its edges are the same as the hover and open washes: a row
/// background follows the list's row frame, and the last subtask's wash hung below the card. Between rows it reaches
/// over the 1pt row insets so the card has no seams.
struct MacSubtaskGroupBackground: View {
    let role: TaskGroupRole

    var body: some View {
        let top: CGFloat = role == .head ? Theme.controlRadius : 0
        let bottom: CGFloat = role == .end ? Theme.controlRadius : 0
        UnevenRoundedRectangle(
            topLeadingRadius: top, bottomLeadingRadius: bottom, bottomTrailingRadius: bottom, topTrailingRadius: top,
            style: .continuous
        )
        .fill(Color.primary.opacity(0.035))
        .padding(.top, role == .head ? 0 : -1)
        .padding(.bottom, role == .end ? 0 : -1)
    }
}

extension TaskGroupRole {
    /// The bottom inset under a card's last row: the usual 1pt plus room before the next task.
    static let endGap: CGFloat = 5
}
#endif
