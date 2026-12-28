import SwiftUI

/// The mark on a task row with comments the user has not read (design: read/unread option A). The title also turns
/// semibold; opening the task clears both.
struct UnreadDot: View {
    var body: some View {
        Circle()
            .fill(Color(.primary))
            .frame(width: 8, height: 8)
            .accessibilityHidden(true)
    }
}
