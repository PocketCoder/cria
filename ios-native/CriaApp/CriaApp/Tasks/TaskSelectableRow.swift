import CriaKit
import SwiftUI

/// A task row while its screen is selecting: a tick circle in front, and a tap ticks or unticks it.
struct TaskSelectableRow: View {
    let item: TaskListItem
    var showProject = false
    var tree = TaskRowTree()
    let selection: TaskSelection

    var body: some View {
        let picked = selection.contains(item.task.localId)
        Button { selection.toggle(item.task.localId) } label: {
            HStack(spacing: 10) {
                Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(picked ? Color(.primary) : Color(.mutedForeground))
                    .accessibilityHidden(true)
                TaskRowView(item: item, showProject: showProject, tree: tree, selecting: true) {}
                    .allowsHitTesting(false)
            }
            #if os(iOS)
            .padding(.leading, 16)
            #endif
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
        .accessibilityAddTraits(picked ? .isSelected : [])
    }
}
