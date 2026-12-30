import CriaKit
import SwiftUI

/// Drag a table row onto another to move it there. The row's first cell (or the whole compact row) is the handle;
/// the whole row is a drop target. `onMove` gets the dragged task and the task it was dropped on.
struct TableRowReorder: ViewModifier {
    let id: String
    let onMove: (String, String) -> Void

    func body(content: Content) -> some View {
        content.modifier(TableDragHandle(id: id, isHandle: true)).modifier(TableDropTarget(id: id, onMove: onMove))
    }
}

/// Lifts the row, where `isHandle`.
struct TableDragHandle: ViewModifier {
    let id: String
    let isHandle: Bool

    func body(content: Content) -> some View {
        if isHandle {
            content.draggable(KanbanPayload.make(id))
        } else {
            content
        }
    }
}

/// Takes a dropped row, where there is an `onMove`.
struct TableDropTarget: ViewModifier {
    let id: String
    let onMove: ((String, String) -> Void)?

    func body(content: Content) -> some View {
        if let onMove {
            content.dropDestination(for: String.self) { items, _ in
                guard let movedId = items.first.flatMap(KanbanPayload.taskId(from:)), movedId != id else { return false }
                onMove(movedId, id)
                return true
            }
        } else {
            content
        }
    }
}

extension TableViewScreen {
    /// The table view's id, else the project's first table view, else its list view.
    private func reorderViewLocalId() -> String? {
        if let viewLocalId { return viewLocalId }
        let all = (try? services.store.views(forProject: projectLocalId)) ?? []
        if let table = all.first(where: { $0.viewKind == .table }) { return table.localId }
        return try? services.store.listViewLocalId(projectLocalId: projectLocalId)
    }

    /// Moves a row to where another sits and saves the order as positions, as in the list view. A drag means manual
    /// order, so any column sort is dropped (otherwise the next refresh would sort the row back).
    func moveRow(_ movedId: String, onto overId: String) {
        let ids = rows.map(\.task.localId)
        guard let from = ids.firstIndex(of: movedId), let target = ids.firstIndex(of: overId), from != target else { return }
        #if os(macOS)
        // Subtasks sit under their parent here: a drop that would take one out (or put a row among another's
        // subtasks) would snap back on screen yet still save, so only rows with the same parent swap places.
        if sortKeys.isEmpty {
            let parentOf = TableNesting.parents(of: ids, children: nesting.value.children)
            guard parentOf[movedId] == parentOf[overId] else { return }
        }
        #endif
        var order = ids
        order.move(fromOffsets: IndexSet(integer: from), toOffset: target > from ? target + 1 : target)
        do {
            guard let viewId = reorderViewLocalId() else { return }
            optimistic.set(order, over: manualOrder())
            try services.store.applyListReorder(orderedIds: order, movedId: movedId, viewLocalId: viewId)
            sortText = ""
            reorders += 1
        } catch {
            optimistic = OptimisticOrder()
            editFailure = ErrorMessage.text(for: error)
        }
    }
}
