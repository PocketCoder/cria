import CriaKit
import Observation
import SwiftUI

/// What a board's cards ask for: a subtask's title, a date, or a failure to show. One per board rather than a set of
/// alerts and a sheet on every card, which made each column costly to build as it scrolled into view.
@MainActor @Observable
final class KanbanPrompts {
    var request: TaskQuickRequest?
    /// The card that asked. Kept after its prompt closes, so the text does not change while the prompt animates away.
    private(set) var target: TaskQuickTarget?
    @ObservationIgnored private(set) var onSubtask: (TaskRecord) -> Void = { _ in }

    func show(_ request: TaskQuickRequest, for task: TaskRecord, onSubtask: @escaping (TaskRecord) -> Void = { _ in }) {
        target = TaskQuickTarget(task)
        self.onSubtask = onSubtask
        self.request = request
    }

    /// The alert for a change to a card that was refused.
    func fail(_ error: Error, for task: TaskRecord) {
        show(.failed(ErrorMessage.text(for: error)), for: task)
        Haptics.error()
    }
}

/// Presents a board's `KanbanPrompts`. Reads them here, so a prompt opening does not redraw the board.
struct KanbanPromptHost: ViewModifier {
    let services: AppServices
    @Bindable var prompts: KanbanPrompts

    func body(content: Content) -> some View {
        content.modifier(TaskQuickPrompts(
            services: services, target: prompts.target, request: $prompts.request, onSubtask: { prompts.onSubtask($0) }
        ))
    }
}
