import CriaKit
import SwiftUI

/// A task's priority written out, beside the ring that shows it as a colour.
struct PriorityChip: View {
    let priority: Int

    /// High and up always; every priority when the user has asked the system not to rely on colour.
    static func shows(_ task: TaskRecord, differentiates: Bool) -> Bool {
        !task.done && task.priority >= (differentiates ? 1 : 3)
    }

    var body: some View {
        if let name = TableCells.priorityName(priority) {
            CriaChip(
                text: name, systemImage: TaskSymbol.priority,
                tint: ThemeToken.priority(priority).map { Color($0) } ?? Color(.mutedForeground)
            )
        }
    }
}
