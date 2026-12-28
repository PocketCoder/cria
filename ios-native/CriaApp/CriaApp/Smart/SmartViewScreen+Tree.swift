import CriaKit
import SwiftUI

extension SmartViewScreen {
    /// A group's rows, without the subtasks an open card is showing itself.
    func rows(_ items: [TaskListItem]) -> [NestedTaskItem] {
        TaskListNesting.underOpenCard(live.value.nesting.rows(for: items, expanded: expanded), inline)
    }

    /// A row's tree context: depth, subtask progress, collapse state and its place in a subtask group.
    func tree(for row: NestedTaskItem, edges: TaskGroupEdges) -> TaskRowTree {
        let id = row.id
        return TaskRowTree(
            depth: row.depth,
            progress: live.value.nesting.progress[id],
            isCollapsed: row.hasChildren ? !expanded.contains(id) : nil,
            onToggleCollapsed: {
                withMotion(.snappy) {
                    if expanded.contains(id) { expanded.remove(id) } else { expanded.insert(id) }
                }
            },
            // Under its parent the caption would repeat what the indent already says.
            parentTitle: row.depth == 0 ? live.value.parentTitles[id] : nil,
            groupRole: edges.role(id),
            guides: edges.guides[id] ?? SubtaskGuides(),
            reservesDisclosure: edges.hasParents
        )
    }
}
