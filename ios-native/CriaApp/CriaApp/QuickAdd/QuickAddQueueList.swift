import CriaKit
import SwiftUI

/// A task waiting in quick add's list.
struct QueuedQuickAdd: Identifiable {
    let id = UUID()
    var item: QuickAddBatchItem
}

/// The queued tasks above the field, each with its subtask count. Any can be removed.
struct QuickAddQueueList: View {
    @Binding var queue: [QueuedQuickAdd]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(queue.count) to add").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                Spacer()
                Button("Clear", role: .destructive) { withMotion(.snappy) { queue = [] } }
                    .font(Theme.caption)
                    .buttonStyle(.borderless)
                    .macPointer()
            }
            if queue.count > Self.rowsBeforeScrolling {
                ScrollView { rows }.frame(height: Self.scrollHeight)
            } else {
                rows
            }
        }
    }

    #if os(macOS)
    /// The Mac panel lists every queued task; only a list long enough to push the panel off the screen scrolls.
    private static let rowsBeforeScrolling = 15
    private static let scrollHeight: CGFloat = 450
    #else
    /// The iPhone sheet keeps the field in view: past four tasks the list scrolls.
    private static let rowsBeforeScrolling = 4
    private static let scrollHeight: CGFloat = 150
    #endif

    private var rows: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(queue.enumerated()), id: \.element.id) { index, entry in
                row(index, entry)
            }
        }
    }

    private func row(_ index: Int, _ entry: QueuedQuickAdd) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "circle")
                .font(.caption)
                .foregroundStyle(Color(.mutedForeground))
                .accessibilityHidden(true)
            Text(entry.item.input.title).font(Theme.rowSubtitle).lineLimit(1)
            let subtaskCount = entry.item.subtaskTitles.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count
            if subtaskCount > 0 {
                Text("\(subtaskCount) subtask\(subtaskCount == 1 ? "" : "s")").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
            Spacer(minLength: 4)
            Button {
                withMotion(.snappy) { _ = queue.remove(at: index) }
            } label: {
                Image(systemName: "xmark").frame(width: 28, height: 28).criaHitTarget(drawn: 28, keepsLayout: true)
            }
            .macPointer()
            .accessibilityLabel("Remove \(entry.item.input.title)")
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Color(.foreground))
    }
}
