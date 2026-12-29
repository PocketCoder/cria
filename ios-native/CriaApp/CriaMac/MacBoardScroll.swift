import Observation
import SwiftUI

/// Whether the board is moving sideways. While it is, its columns take no pointer: every scroll step otherwise makes
/// SwiftUI and AppKit look through each card for what is under the pointer (hover, cursor), the largest single cost
/// in a profile of a sideways scroll.
@MainActor @Observable
final class MacBoardScroll {
    private(set) var isMoving = false

    /// A dragged card still needs its drop targets while the board scrolls under it, so a drag never counts.
    func phaseChanged(to phase: ScrollPhase, dragging: Bool) {
        let moving: Bool
        switch phase {
        case .interacting, .decelerating, .animating: moving = !dragging
        default: moving = false
        }
        if moving != isMoving { isMoving = moving }
    }

    /// A board that goes away mid-scroll never hears that the scroll ended.
    func stop() {
        if isMoving { isMoving = false }
    }
}

/// Reads the state here rather than in the board, so a scroll starting or ending does not redraw the board.
struct MacPointerPause: ViewModifier {
    let scroll: MacBoardScroll

    func body(content: Content) -> some View {
        content
            .allowsHitTesting(!scroll.isMoving)
            .onDisappear { scroll.stop() }
    }
}
