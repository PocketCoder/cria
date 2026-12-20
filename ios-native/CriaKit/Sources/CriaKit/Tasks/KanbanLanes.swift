import Foundation

/// One swimlane of a board grouped by parent: a top-level parent and every task below it on the board, or (with no
/// parent) every task that is neither a parent nor a subtask on the board.
public struct KanbanLane: Equatable, Sendable, Identifiable {
    /// The lane's parent, drawn as its header instead of as a card. Nil for the "No parent" lane.
    public let parent: TaskRecord?
    /// The bucket local id the parent sits in.
    public let parentColumn: String?
    /// The lane's cards by bucket local id, in column order.
    public let cells: [String: [TaskRecord]]
    public var id: String { parent?.localId ?? "" }

    public func cell(_ bucketLocalId: String) -> [TaskRecord] { cells[bucketLocalId] ?? [] }
}

/// Groups a board into swimlanes by parent. Each task joins the lane of its top-most ancestor on the board, so a
/// sub-subtask stays with its family. A parent with no subtask on the board is an ordinary task. Lanes follow
/// board order (columns left to right, then position); the "No parent" lane comes last.
public enum KanbanLanes {
    public static func plan(
        columns: [KanbanColumn], children: [String: [String]], shows: (TaskRecord) -> Bool = { _ in true }
    ) -> [KanbanLane] {
        var columnOf: [String: String] = [:]
        var order: [TaskRecord] = []
        for column in columns {
            for task in column.tasks where columnOf[task.localId] == nil {
                columnOf[task.localId] = column.bucket.localId
                order.append(task)
            }
        }
        // The first parent on the board, in board order, so the choice does not depend on hashing.
        var parentOf: [String: String] = [:]
        for task in order {
            for kid in children[task.localId] ?? [] where kid != task.localId && columnOf[kid] != nil && parentOf[kid] == nil {
                parentOf[kid] = task.localId
            }
        }
        func root(_ id: String) -> String {
            var current = id
            var seen: Set<String> = [id]
            while let next = parentOf[current], seen.insert(next).inserted { current = next }
            return current
        }
        let heads = Set(parentOf.keys.map(root))
        var cells: [String: [String: [TaskRecord]]] = [:]
        for task in order where !heads.contains(task.localId) && shows(task) {
            let lane = parentOf[task.localId] == nil ? "" : root(task.localId)
            cells[lane, default: [:]][columnOf[task.localId] ?? "", default: []].append(task)
        }
        var lanes = order.filter { heads.contains($0.localId) && (shows($0) || cells[$0.localId] != nil) }.map {
            KanbanLane(parent: $0, parentColumn: columnOf[$0.localId], cells: cells[$0.localId] ?? [:])
        }
        if let loose = cells[""] { lanes.append(KanbanLane(parent: nil, parentColumn: nil, cells: loose)) }
        return lanes
    }
}
