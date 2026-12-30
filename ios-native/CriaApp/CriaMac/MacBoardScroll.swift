import Observation
import SwiftUI

/// Whether a scroll view (the board, the Gantt or the table) is moving. While it is, its content takes no pointer:
/// every scroll step otherwise makes SwiftUI and AppKit look through each card or row for what is under the pointer
/// (hover, cursor), the largest single cost in a profile of a scroll.
@MainActor @Observable
final class MacBoardScroll {
    private(set) var isMoving = false

    /// A dragged card or bar still needs its drop targets while the view scrolls under it, so a drag never counts.
    func phaseChanged(to phase: ScrollPhase, dragging: Bool) {
        let moving: Bool
        switch phase {
        case .interacting, .decelerating, .animating: moving = !dragging
        default: moving = false
        }
        if moving != isMoving { isMoving = moving }
    }

    /// A view that goes away mid-scroll never hears that the scroll ended.
    func stop() {
        if isMoving { isMoving = false }
    }
}

/// Reads the state here rather than in the screen, so a scroll starting or ending does not redraw it.
struct MacPointerPause: ViewModifier {
    let scroll: MacBoardScroll

    func body(content: Content) -> some View {
        content
            .allowsHitTesting(!scroll.isMoving)
            .onDisappear { scroll.stop() }
    }
}
