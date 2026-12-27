import SwiftUI

/// Chips that wrap onto a new line instead of truncating.
struct FlowChips: Layout {
    var spacing: CGFloat = 6
    /// Between wrapped lines: wider on touch, where each chip's tap area reaches past the chip.
    #if os(iOS)
    var lineSpacing: CGFloat = 14
    #else
    var lineSpacing: CGFloat = 6
    #endif

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.last.map { $0.maxY } ?? 0
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = arrange(width: bounds.width, subviews: subviews)
        for row in rows {
            var cursor = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: cursor, y: bounds.minY + row.minY), proposal: ProposedViewSize(size))
                cursor += size.width + spacing
            }
        }
    }

    private struct Row {
        var indices: [Int] = []
        var minY: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
        var maxY: CGFloat { minY + height }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            var row = rows[rows.count - 1]
            if !row.indices.isEmpty, row.width + spacing + size.width > width {
                rows.append(Row(minY: row.maxY + lineSpacing))
                row = rows[rows.count - 1]
            }
            row.width += (row.indices.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
            rows[rows.count - 1] = row
        }
        return rows.filter { !$0.indices.isEmpty }
    }
}
