import CriaKit
import SwiftUI

/// A card's assignees as overlapping initials, up to three and then a count.
struct KanbanAvatars: View {
    let assignees: [AssigneeRecord]

    var body: some View {
        HStack(spacing: -4) {
            ForEach(assignees.prefix(3), id: \.id) { person in
                Text(AssigneeRow.initials(AssigneesSection.name(person)))
                    .font(.system(size: 12, weight: .semibold))
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(Color(.primary))
                    .frame(width: 22, height: 22)
                    .background(Color(.heather600).opacity(0.2), in: Circle())
                    .overlay { Circle().strokeBorder(Color(.cell), lineWidth: 1.5) }
            }
            if assignees.count > 3 {
                Text("+\(assignees.count - 3)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color(.mutedForeground))
                    .padding(.leading, 6)
            }
        }
        .accessibilityHidden(true)
    }
}

/// What follows the pointer while a card is dragged: the card lifted, tilted a little, with a soft shadow.
struct KanbanDragPreview: View {
    let title: String

    var body: some View {
        HStack(spacing: Theme.checkGap) {
            Circle().strokeBorder(Color(.mutedForeground), lineWidth: 1.5).frame(width: 16, height: 16)
            Text(title)
                .font(Theme.rowSubtitle.weight(.medium))
                .foregroundStyle(Color(.foreground))
                .lineLimit(2)
        }
        .padding(12)
        .frame(width: 240, alignment: .leading)
        .background(Color(.cell), in: RoundedRectangle(cornerRadius: KanbanCardView.radius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: KanbanCardView.radius, style: .continuous).strokeBorder(Color(.primary), lineWidth: 1.5)
        }
        .rotationEffect(.degrees(-1.5))
        .padding(16)
        .shadow(color: .black.opacity(0.35), radius: 16, y: 10)
    }
}

/// Makes a card draggable, with the card lifted at a slight tilt as the preview. `onDrag` rather than `draggable`, so
/// the board hears the drag begin.
struct KanbanCardDrag: ViewModifier {
    let task: TaskRecord
    /// Nil leaves the card where it is.
    let onStart: (() -> Void)?

    @ViewBuilder func body(content: Content) -> some View {
        if let onStart {
            content.onDrag {
                onStart()
                return NSItemProvider(object: KanbanPayload.make(task.localId) as NSString)
            } preview: {
                KanbanDragPreview(title: task.title)
            }
        } else {
            content
        }
    }
}
