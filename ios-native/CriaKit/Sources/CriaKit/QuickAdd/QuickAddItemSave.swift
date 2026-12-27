import Foundation

public extension CriaStore {
    /// Creates one quick-add task with its typed subtasks, all or nothing: when a subtask is refused (a
    /// `+project` that is archived, say), what was already created is deleted again, so trying again cannot make duplicates.
    /// The item is saved on its own, so `isSubtask` is not read.
    @discardableResult
    func persistQuickAddItem(_ item: QuickAddBatchItem, parse: (String) -> QuickAddResult) throws -> [TaskRecord] {
        let parent = try persistQuickAdd(
            item.input, labelTitles: item.labelTitles, assigneeUsernames: item.assigneeUsernames, reminders: item.reminders
        )
        var created = [parent]
        do {
            for title in item.subtaskTitles where !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                created.append(try createSubtask(parentLocalId: parent.localId, parsed: parse(title)))
            }
        } catch {
            for record in created.reversed() { try? deleteTask(localId: record.localId) }
            throw error
        }
        return created
    }
}
