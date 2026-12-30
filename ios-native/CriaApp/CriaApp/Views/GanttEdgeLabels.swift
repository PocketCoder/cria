import CriaKit
import Observation
import SwiftUI

/// The part of the chart in view. Kept in its own object, so scrolling redraws only the labels that read it and
/// not the chart's grid, bars and arrows.
@MainActor @Observable
final class GanttViewport {
    var rect = CGRect.zero
    /// The Mac's chart rows in or near view. The first value covers any window until the scroll view reports.
    var rows = 0..<64

    /// Whether a chart row is worth drawing. iOS draws them all.
    func shows(row: Int) -> Bool {
        #if os(macOS)
        rows.contains(row)
        #else
        true
        #endif
    }
}

/// The bars of the rows in view, and of the one being dragged wherever it is. Its own view, so scrolling to other rows
/// redraws these and not the chart.
struct GanttRowWindow<Content: View>: View {
    let viewport: GanttViewport
    let placements: [GanttPlacement]
    let rows: GanttRows
    let keeps: String?
    let content: (GanttPlacement, Int) -> Content

    var body: some View {
        let shown = placements.enumerated().filter {
            $0.element.taskLocalId == keeps || viewport.shows(row: rows.row(of: $0.offset))
        }
        ForEach(shown, id: \.element.taskLocalId) { index, place in content(place, index) }
    }
}

/// Bars scrolled out of view keep a label at the edge they are past, the later ones with their start day; a tap opens
/// the task.
struct GanttEdgeLabels: View {
    let viewport: GanttViewport
    let placements: [GanttPlacement]
    let nodes: [GanttNode]
    let rows: GanttRows
    /// The rows scroll with the view (iOS), so labels move up and down with them.
    let followsRows: Bool
    let onOpen: (String) -> Void

    var body: some View {
        let visible = viewport.rect
        ZStack(alignment: .topLeading) {
            ForEach(Array(placements.enumerated()), id: \.element.taskLocalId) { index, place in
                let top = GanttChart.Layout.header + GanttChart.Layout.barTop(rows.row(of: index))
                let rowY = top - (followsRows ? visible.minY : 0)
                if visible.width > 0, viewport.shows(row: rows.row(of: index)), rowY >= (followsRows ? 0 : GanttChart.Layout.header - 4) {
                    if place.left + place.width < visible.minX {
                        label("\u{2039} \(nodes[index].title)", id: place.taskLocalId, leading: true)
                            .offset(y: rowY)
                    } else if place.left > visible.maxX {
                        let starts = DueDates.label(GanttTree.iso(fromDay: place.resolved.start), now: Date())
                        label("\(nodes[index].title) \u{00B7} \(starts) \u{203A}", id: place.taskLocalId, leading: false)
                            .offset(x: visible.width, y: rowY)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
    }

    private func label(_ text: String, id: String, leading: Bool) -> some View {
        Button { onOpen(id) } label: {
            Text(text)
                .font(Theme.caption)
                .foregroundStyle(Color(.mutedForeground))
                .lineLimit(1)
                .padding(.horizontal, 9)
                .frame(height: GanttChart.Layout.bar - 4)
                .background(Color(.muted), in: UnevenRoundedRectangle(
                    topLeadingRadius: leading ? 0 : Theme.controlRadius, bottomLeadingRadius: leading ? 0 : Theme.controlRadius,
                    bottomTrailingRadius: leading ? Theme.controlRadius : 0, topTrailingRadius: leading ? Theme.controlRadius : 0
                ))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .alignmentGuide(.leading) { leading ? 0 : $0.width }
        .padding(.top, 2)
    }
}
