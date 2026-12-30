import Foundation

public extension CriaStore {
    /// Creates one quick-add task with its typed subtasks in one transaction: when a subtask is refused (a `+project`
    /// that is archived, say), nothing is saved, so trying again cannot make duplicates.
    @discardableResult
    func persistQuickAddItem(_ item: QuickAddBatchItem, parse: (String) -> QuickAddResult) throws -> [TaskRecord] {
        let projects = try projects()
        let subtasks = try item.subtaskTitles
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map { title in
                try QuickAddBatchItem(
                    parsed: parse(title), projectLocalId: item.input.projectLocalId, projects: projects,
                    untitled: "A subtask needs a title."
                )
            }
        return try userWrite(announcing: [.tasks, .labels, .outbox]) { connection in
            let parent = try CriaStore.insertQuickAdd(connection, item)
            return try [parent] + subtasks.map { try CriaStore.insertSubtask(connection, $0, parentLocalId: parent.localId) }
        }
    }
}
