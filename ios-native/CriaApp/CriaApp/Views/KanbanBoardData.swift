import CriaKit
import SwiftUI

/// The board's columns, plus each card's labels for the chips.
struct KanbanBoardData: Equatable, Sendable {
    var columns: [KanbanColumn] = []
    var labels: [String: [LabelRecord]] = [:]
    /// Every label, for the filter's label choices.
    var allLabels: [LabelRecord] = []
    /// Parent local id to its subtasks' local ids, for nesting subtasks inside their parent's card.
    var children: [String: [String]] = [:]
    /// Each card's parent title and subtask progress, wherever the parent or subtasks are.
    var subtaskInfo = KanbanSubtaskInfo()
    /// Each card's assignees, for its avatars.
    var assignees: [String: [AssigneeRecord]] = [:]

    /// Label local ids by task, for `BoardFilter`.
    var labelIds: [String: [String]] { labels.mapValues { $0.map(\.localId) } }
}

struct BucketEdit: Identifiable {
    let bucket: BucketRecord
    /// False for the last column: the server refuses to delete a view's only bucket.
    let canDelete: Bool
    var id: String { bucket.localId }
}

/// The role a column can take for its view.
enum KanbanBucketRole {
    case done, defaultColumn
}

/// How wide a board column is.
enum KanbanColumnWidth {
    /// About 85% of the screen, so the next column peeks in, within 280 to 340 points. Larger text widens the cap,
    /// and accessibility sizes take nearly the whole width so titles and chips are not squeezed.
    static func of(_ available: CGFloat, typeSize: DynamicTypeSize) -> CGFloat {
        #if os(macOS)
        // The Mac design's fixed 272pt column; the board scrolls sideways.
        return 272
        #else
        if typeSize.isAccessibilitySize { return available * 0.94 }
        let cap: CGFloat = typeSize >= .xxLarge ? 400 : 340
        return min(max(available * 0.85, 280), cap)
        #endif
    }
}
