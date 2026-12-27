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
#endif
