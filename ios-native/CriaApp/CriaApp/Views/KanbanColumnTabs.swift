import CriaKit
import SwiftUI

/// iPhone board (design v2): the columns as tabs with their counts, the one in view underlined. Tapping a tab
/// scrolls the board to that column; swiping the board moves the underline. A full column's count is red. A card held
/// over a tab turns the board to that column, and one dropped on it goes to the column's end.
struct KanbanColumnTabs: View {
    let columns: [KanbanColumn]
    @Binding var shown: String?
    var takesDrops = false
    var onDrop: (String, KanbanColumn) -> Void = { _, _ in }
    /// The tab a dragged card is over.
    @State private var hovered: String?

    private var current: String? { shown ?? columns.first?.bucket.localId }

    var body: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                HStack(spacing: 18) {
                    ForEach(columns, id: \.bucket.localId) { column in tab(column) }
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            // `initial`: a board that opens on a later column has its tab in view too.
            .onChange(of: current, initial: true) { _, id in
                guard let id else { return }
                withMotion(.snappy(duration: 0.2)) { reader.scrollTo(id, anchor: .center) }
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Color(.border)).frame(height: 1) }
        .padding(.top, 6)
    }

    private func tab(_ column: KanbanColumn) -> some View {
        let selected = column.bucket.localId == current
        let count = column.bucket.limit > 0 ? "\(column.tasks.count)/\(column.bucket.limit)" : "\(column.tasks.count)"
        return Button {
            withMotion(.snappy(duration: 0.25)) { shown = column.bucket.localId }
        } label: {
            HStack(spacing: 5) {
                Text(column.bucket.title).lineLimit(1)
                Text(count)
                    .fontWeight(.medium)
                    .monospacedDigit()
                    .foregroundStyle(column.atLimit ? Color(.destructive) : Color(.mutedForeground))
            }
            .font(Theme.rowSubtitle.weight(.semibold))
            .foregroundStyle(selected ? Color(.foreground) : Color(.mutedForeground))
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) {
                if selected { Rectangle().fill(Color(.primary)).frame(height: 2) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background {
            if hovered == column.bucket.localId {
                RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                    .fill(Color(.primary).opacity(0.14))
                    .padding(.horizontal, -8)
            }
        }
        .modifier(KanbanDropTarget(enabled: takesDrops, onTargetChange: { over in
            if over { hovered = column.bucket.localId } else if hovered == column.bucket.localId { hovered = nil }
        }, action: { taskId in
            hovered = nil
            onDrop(taskId, column)
            return true
        }))
        .task(id: hovered == column.bucket.localId) {
            guard hovered == column.bucket.localId else { return }
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            withMotion(.snappy(duration: 0.3)) { shown = column.bucket.localId }
        }
        .id(column.bucket.localId)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel("\(column.bucket.title), \(column.tasks.count) tasks\(column.atLimit ? ", full" : "")")
    }
}

// MARK: New column

extension KanbanBoardView {
    var addBucketButton: some View {
        #if os(macOS)
        // The Mac design's dashed "New column" tile, 200×46.
        Button { addingBucket = true } label: {
            Label("New column", systemImage: "plus")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color(.primary))
                .frame(width: 200, height: 46)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .strokeBorder(Color(.primary).opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
        #else
        Button { addingBucket = true } label: {
            Label("Add column", systemImage: "plus")
                .font(Theme.rowSubtitle.weight(.medium))
                .foregroundStyle(Color(.primary))
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                        .strokeBorder(Color(.primary).opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                )
        }
        .buttonStyle(.plain)
        .macPointer()
        #endif
    }
}
