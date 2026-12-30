#if os(iOS)
import CriaKit
import SwiftUI

/// Turns the board a column at a time while a dragged card is held at the screen's left or right edge. On screen only
/// during a drag, so it never takes a tap or a swipe. A card let go here goes back where it was.
struct KanbanEdgePager: View {
    /// -1 for the column to the left, 1 for the one to the right.
    let turn: (Int) -> Void
    @State private var side = 0
    private static let width: CGFloat = 32

    var body: some View {
        HStack(spacing: 0) {
            edge(-1)
            // Only the edges take the card: the columns between them must still get it.
            Color.clear.allowsHitTesting(false)
            edge(1)
        }
        .task(id: side) {
            guard side != 0 else { return }
            try? await Task.sleep(for: .milliseconds(350))
            while !Task.isCancelled {
                turn(side)
                try? await Task.sleep(for: .milliseconds(900))
            }
        }
        .accessibilityHidden(true)
    }

    private func edge(_ step: Int) -> some View {
        Color.clear
            .frame(width: Self.width)
            .contentShape(Rectangle())
            .dropDestination(for: String.self) { _, _ in false } isTargeted: { over in
                if over { side = step } else if side == step { side = 0 }
            }
    }
}
#else
import AppKit
import SwiftUI

/// The Mac's edge pager: scrolls the board sideways while a dragged card is held near its left or right edge. It
/// watches the pointer rather than laying drop targets over the edges, so a card let go there still lands in the
/// column, and it runs only during a drag.
struct MacKanbanEdgeScroll: ViewModifier {
    let dragging: Bool
    @State private var position = ScrollPosition()
    @State private var board = Board()

    /// Not observed: noting the geometry redraws nothing.
    private final class Board {
        var frame = CGRect.zero
        var geometry: ScrollGeometry?
    }

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: ScrollGeometry.self, of: { $0 }, action: { _, new in board.geometry = new })
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }, action: { board.frame = $0 })
            .task(id: dragging) {
                if dragging { await follow() }
            }
    }

    /// Ends with the button: a drag dropped on nothing sends no event.
    private func follow() async {
        var held = 0
        while !Task.isCancelled, NSEvent.pressedMouseButtons & 1 != 0 {
            try? await Task.sleep(for: .milliseconds(16))
            let side = edge()
            held = side == 0 ? 0 : held + 1
            // About a third of a second at the edge first, as on the iPhone, so passing over it does nothing.
            guard held > 20, let geometry = board.geometry else { continue }
            let insets = geometry.contentInsets
            let now = geometry.contentOffset.x + insets.leading
            let end = max(0, geometry.contentSize.width + insets.leading + insets.trailing - geometry.containerSize.width)
            let next = min(max(now + CGFloat(side) * 10, 0), end)
            if next != now { position.scrollTo(x: next) }
        }
    }

    /// -1 at the left edge, 1 at the right, 0 elsewhere or outside the board.
    private func edge() -> Int {
        guard let window = NSApp.mainWindow, window.frame.contains(NSEvent.mouseLocation) else { return 0 }
        let pointer = window.mouseLocationOutsideOfEventStream.x
        guard pointer >= board.frame.minX, pointer <= board.frame.maxX else { return 0 }
        if pointer < board.frame.minX + 40 { return -1 }
        return pointer > board.frame.maxX - 40 ? 1 : 0
    }
}
#endif
