import CriaKit
import SwiftUI

/// The month names over the days. The month in view keeps its name on screen as its days scroll. Its own view, so
/// scrolling redraws the names and not the chart.
struct GanttMonthNames: View {
    /// Room for a full name ("September 2026"); a narrower month shows three letters.
    private static let nameWidth = 130.0

    let viewport: GanttViewport
    let range: GanttDayRange
    let dayWidth: Double

    var body: some View {
        let leading = viewport.rect.minX
        Canvas { context, _ in
            for month in GanttGeometry.monthGroups(low: range.low, totalDays: range.totalDays, dayWidth: dayWidth) {
                // A month cut short at the chart's start has no room for a name.
                guard month.width >= 40 else { continue }
                let name = month.width < Self.nameWidth ? String(month.label.prefix(3)) : month.label
                let label = Text(name).font(Theme.caption.weight(.semibold)).foregroundStyle(Color(.foreground))
                let pinned = min(leading, month.left + max(month.width - Self.nameWidth, 0))
                context.draw(label, at: CGPoint(x: max(month.left, pinned) + 8, y: 12), anchor: .leading)
            }
        }
        .frame(width: Double(range.totalDays) * dayWidth, height: 24)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if os(iOS)
/// Section names over their bars, kept at the screen's left edge as the days scroll (iOS 18; before that they sit at
/// the chart's start). The Mac names them in its task column.
struct GanttSectionHeadings: View {
    let viewport: GanttViewport
    let headings: [GanttHeading]

    var body: some View {
        let leading = max(viewport.rect.minX, 0)
        ForEach(headings, id: \.row) { heading in
            GanttHeadingLabel(heading: heading)
                .padding(.horizontal, 16)
                .frame(height: GanttChart.Layout.row, alignment: .bottom)
                .offset(x: leading, y: GanttChart.Layout.header + Double(heading.row) * GanttChart.Layout.row)
                .allowsHitTesting(false)
        }
    }
}
#endif
