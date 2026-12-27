import CriaKit
import SwiftUI

/// The timeline itself: header, grid, today line, arrows and bars on one coordinate space. The chart is at least
/// as tall as the space it is given, so the grid and the today line run to the bottom even with few bars.
struct GanttChart: View {
    let services: AppServices
    let data: GanttData
    let nodes: [GanttNode]
    /// The chart row of each node, and the section headings between them.
    let rows: GanttRows
    let range: GanttDayRange
    let dayWidth: Double
    let weekZoom: Bool
    /// Bumped by the Today button to bring today back into view.
    var todayRequests = 0
    /// The project's colour, which the Mac's bars use when a task has none of its own.
    var projectColour: String?
    /// iOS row reorder mode: bars drag up and down instead of changing dates. `onReorder` gets the row offset.
    var reordering = false
    var onReorder: (String, Int) -> Void = { _, _ in }
    @State private var drag: GanttDrag?
    /// iOS: a row is lifted to reorder it.
    @State private var rowLifted = false
    @State private var dropTargeted = false
    /// Counts bars dropped in from the no-dates tray, for the drop haptic.
    @State private var trayDrops = 0
    /// The part of the chart in view, for the labels of bars scrolled out of it.
    @State private var viewport = CGRect.zero
    @Environment(NavigationModel.self) private var navigation
    @Environment(UndoCenter.self) private var undo: UndoCenter?

    private static let todayId = "gantt-today"

    /// Row and header sizes (design v2): a 52pt header of month names over day numbers, 26pt bars in 40pt rows on the
    /// Mac (beside a 240pt task column) and 44pt rows on iOS. No row hairlines.
    enum Layout {
        static let header = 52.0
        static let bar = 26.0
        #if os(macOS)
        static let row = 40.0
        static let taskColumn = 240.0
        #else
        static let row = 44.0
        #endif

        static func barTop(_ index: Int) -> Double { Double(index) * row + (row - bar) / 2 }

        static func chartHeight(rows: Int, minimum: Double) -> Double { max(header + Double(max(rows, 0)) * row, minimum) }
    }

    private var chartWidth: Double { Double(range.totalDays) * dayWidth }

    private var placements: [GanttPlacement] {
        GanttGeometry.placements(visible: nodes, range: range, drag: drag, chartWidth: chartWidth, dayWidth: dayWidth)
    }

    var body: some View {
        GeometryReader { geometry in
            let height = Layout.chartHeight(rows: rows.total, minimum: geometry.size.height)
            ScrollViewReader { scroller in
                scrollers(height: height)
                // Open on today, not the earliest date. Waiting a tick lets the content lay out first.
                .task {
                    await Task.yield()
                    scroller.scrollTo(Self.todayId, anchor: UnitPoint(x: 0.5, y: 0))
                }
                .onChange(of: dayWidth) { _, _ in
                    scroller.scrollTo(Self.todayId, anchor: UnitPoint(x: 0.5, y: 0))
                }
                .onChange(of: todayRequests) { _, _ in
                    withAnimation(.snappy(duration: 0.35)) {
                        scroller.scrollTo(Self.todayId, anchor: UnitPoint(x: 0.5, y: 0))
                    }
                }
            }
        }
        .overlay {
            if nodes.isEmpty {
                ContentUnavailableView {
                    Label("No tasks with dates yet", systemImage: "calendar.badge.plus")
                } description: {
                    Text("Drag one from below, or tap it to add a start and end date.")
                }
                .allowsHitTesting(false)
            }
        }
    }

    @ViewBuilder private func scrollers(height: Double) -> some View {
        #if os(macOS)
        // The task column scrolls up and down with the rows but stays put while the days scroll sideways.
        ScrollView(.vertical) {
            HStack(alignment: .top, spacing: 0) {
                GanttTaskColumn(nodes: nodes, rows: rows, height: height, onOpen: open, onReorder: onReorder)
                Divider()
                ScrollView(.horizontal) { chart(height: height) }
                    .onScrollGeometryChange(for: CGRect.self, of: Self.visibleRect, action: { viewport = $1 })
                    .overlay(alignment: .topLeading) { edgeLabels(followsRows: false) }
            }
        }
        #else
        // A lifted bar keeps the chart still, or the drag would scroll it as well.
        let holds = drag != nil || rowLifted
        if #available(iOS 18, *) {
            ScrollView([.horizontal, .vertical]) { chart(height: height) }
                .scrollDisabled(holds)
                .onScrollGeometryChange(for: CGRect.self, of: Self.visibleRect, action: { viewport = $1 })
                .overlay(alignment: .topLeading) { edgeLabels(followsRows: true) }
        } else {
            ScrollView([.horizontal, .vertical]) { chart(height: height) }
                .scrollDisabled(holds)
        }
        #endif
    }

    @available(iOS 18, macOS 15, *)
    private static func visibleRect(_ geometry: ScrollGeometry) -> CGRect {
        CGRect(origin: geometry.contentOffset, size: geometry.containerSize)
    }

    private func open(_ taskLocalId: String) {
        navigation.state.push(.task(taskLocalId))
    }

    /// A dragged diamond moves the task's deadline and gives it no start or end.
    private func moveDeadline(_ node: GanttNode, by days: Int) {
        guard let due = node.dueDate, let moved = DueDates.shifted(due, days: days) else { return }
        _ = try? undo.updateTask(services, localId: node.taskLocalId, patch: TaskPatch(dueDate: moved))
    }

    private func chart(height: Double) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                drawGrid(&context, height: height)
                drawHeader(&context)
                drawToday(&context, height: height)
                drawArrows(&context)
            }
            .frame(width: chartWidth, height: height)
            .accessibilityHidden(true)
            todayAnchor
            ForEach(Array(placements.enumerated()), id: \.element.taskLocalId) { index, place in
                bar(place, index: index)
            }
            #if os(iOS)
            sectionHeadings
            #endif
        }
        .frame(width: chartWidth, height: height, alignment: .topLeading)
        // The header and rows are drawn at fixed heights, so text stops growing before it would overlap them.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Timeline")
        .background(dropTargeted ? Color(.primary).opacity(0.06) : Color.clear)
        // A task dragged in from the no-dates tray starts on the day it is dropped on.
        .dropDestination(for: String.self) { items, location in
            guard let taskId = items.first.flatMap(KanbanPayload.taskId(from:)) else { return false }
            let start = GanttGeometry.day(atX: location.x, range: range, dayWidth: dayWidth)
            _ = try? undo.setGanttDates(
                services, taskLocalId: taskId, start: start, end: start + GanttMetrics.defaultSpanDays - 1
            )
            trayDrops += 1
            return true
        } isTargeted: { dropTargeted = $0 }
        .sensoryFeedback(.impact(weight: .light), trigger: trayDrops)
    }

    private func bar(_ place: GanttPlacement, index: Int) -> some View {
        GanttBar(
            services: services, place: place, node: nodes[index], dayWidth: dayWidth, drag: $drag,
            height: Layout.bar, fallbackColour: projectColour,
            reordering: reordering,
            onReorder: { moved in onReorder(place.taskLocalId, moved) },
            onLiftRow: { rowLifted = $0 },
            onOpen: { open(place.taskLocalId) },
            onCommit: { start, end in
                if nodes[index].isMilestone {
                    moveDeadline(nodes[index], by: end - place.resolved.end)
                    return
                }
                _ = try? undo.setGanttDates(services, taskLocalId: place.taskLocalId, start: start, end: end)
            }
        )
        .offset(
            x: nodes[index].isMilestone
                ? place.left + place.width - dayWidth / 2 - GanttBar.milestoneWidth(dayWidth) / 2 : place.left,
            y: Layout.header + Layout.barTop(rows.row(of: index))
        )
        // The bar in hand, and its dates, stay above the rows below it.
        .zIndex(drag?.taskLocalId == place.taskLocalId ? 1 : 0)
    }

    #if os(iOS)
    /// Section names over their bars, kept at the screen's left edge as the days scroll (iOS 18; before that they sit
    /// at the chart's start). The Mac names them in its task column.
    private var sectionHeadings: some View {
        ForEach(rows.headings, id: \.row) { heading in
            GanttHeadingLabel(heading: heading)
                .padding(.horizontal, 16)
                .frame(height: Layout.row, alignment: .bottom)
                .offset(x: max(viewport.minX, 0), y: Layout.header + Double(heading.row) * Layout.row)
                .allowsHitTesting(false)
        }
    }
    #endif

    /// An invisible one-day marker at today's column. Its layout frame (not an offset) is what `scrollTo` uses.
    private var todayAnchor: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: max(0, Double(range.today - range.low)) * dayWidth, height: 1)
            Color.clear.frame(width: dayWidth, height: 1).id(Self.todayId)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

}

// MARK: Drawing

extension GanttChart {
    private var ticks: [GanttTick] {
        GanttGeometry.dayTicks(
            low: range.low, totalDays: range.totalDays, dayWidth: dayWidth, weekly: weekZoom,
            firstWeekday: Calendar.cria.firstWeekday
        )
    }

    /// Weekends barely tinted at day zoom, a hairline at each week (or, zoomed out, each tick) and month start.
    private func drawGrid(_ context: inout GraphicsContext, height: Double) {
        let line = Color(.mutedForeground).opacity(0.14)
        let firstWeekday = Calendar.cria.firstWeekday
        for tick in ticks {
            if !weekZoom && tick.isWeekend {
                let shade = Path(CGRect(x: tick.left, y: Layout.header, width: dayWidth, height: height))
                context.fill(shade, with: .color(Color(.foreground).opacity(0.025)))
            }
            if weekZoom || GanttGeometry.weekday(of: tick.day) == firstWeekday {
                context.fill(Path(CGRect(x: tick.left, y: 22, width: 0.5, height: height)), with: .color(line))
            }
        }
        for month in GanttGeometry.monthGroups(low: range.low, totalDays: range.totalDays, dayWidth: dayWidth) {
            context.fill(Path(CGRect(x: month.left, y: 0, width: 1, height: height)), with: .color(line))
        }
        for heading in rows.headings {
            let bottom = Layout.header + Double(heading.row + 1) * Layout.row
            context.fill(Path(CGRect(x: 0, y: bottom - 1, width: chartWidth, height: 1)), with: .color(Color(.border)))
        }
        let rule = Path(CGRect(x: 0, y: Layout.header - 0.5, width: chartWidth, height: 0.5))
        context.fill(rule, with: .color(Color(.border)))
    }

    /// Month names on the first line; day numbers (or week starts) on the second, today in a filled accent pill.
    private func drawHeader(_ context: inout GraphicsContext) {
        for month in GanttGeometry.monthGroups(low: range.low, totalDays: range.totalDays, dayWidth: dayWidth) {
            // A month cut short at the chart's start has no room for its full name, or any.
            guard month.width >= 40 else { continue }
            let name = month.width < 130 ? String(month.label.prefix(3)) : month.label
            let label = Text(name).font(Theme.caption.weight(.semibold)).foregroundStyle(Color(.foreground))
            // The month in view keeps its name on screen as its days scroll.
            let pinned = min(viewport.minX, month.left + max(month.width - 130, 0))
            context.draw(label, at: CGPoint(x: max(month.left, pinned) + 8, y: 12), anchor: .leading)
        }
        for tick in ticks {
            let isToday = tick.day == range.today
            let centre = weekZoom ? tick.left + 4 : tick.left + dayWidth / 2
            if isToday && !weekZoom {
                let pill = CGRect(x: tick.left + 2, y: 26, width: dayWidth - 4, height: 20)
                context.fill(Path(roundedRect: pill, cornerRadius: 6), with: .color(Color(.primary)))
            }
            let label = Text(tick.label)
                .font(isToday ? Theme.caption.weight(.semibold) : Theme.caption)
                .foregroundStyle(isToday ? (weekZoom ? Color(.primary) : Color(.primaryForeground))
                    : tick.isWeekend && !weekZoom ? Color(.mutedForeground).opacity(0.7) : Color(.mutedForeground))
            context.draw(label, at: CGPoint(x: centre, y: 36), anchor: weekZoom ? .leading : .center)
        }
    }

    /// One thin accent line down from today's pill.
    private func drawToday(_ context: inout GraphicsContext, height: Double) {
        // A date range chosen in the filters can leave today out of the chart.
        guard (range.low...range.high).contains(range.today) else { return }
        let todayX = Double(range.today - range.low) * dayWidth + dayWidth / 2
        let marker = Path(CGRect(x: todayX - 0.75, y: Layout.header, width: 1.5, height: height))
        context.fill(marker, with: .color(Color(.primary).opacity(0.7)))
    }

    /// Bars scrolled out of view keep a label at the edge they are past, the later ones with their start day; a tap
    /// opens the task. `followsRows`: the rows scroll with the view (iOS), so labels move up and down with them.
    private func edgeLabels(followsRows: Bool) -> some View {
        let shown = Array(placements.enumerated())
        return ZStack(alignment: .topLeading) {
            ForEach(shown, id: \.element.taskLocalId) { index, place in
                let rowY = Layout.header + Layout.barTop(rows.row(of: index)) - (followsRows ? viewport.minY : 0)
                if viewport.width > 0, rowY >= (followsRows ? 0 : Layout.header - 4) {
                    if place.left + place.width < viewport.minX {
                        edgeLabel("\u{2039} \(nodes[index].title)", id: place.taskLocalId, leading: true)
                            .offset(y: rowY)
                    } else if place.left > viewport.maxX {
                        let starts = DueDates.label(GanttTree.iso(fromDay: place.resolved.start), now: Date())
                        edgeLabel("\(nodes[index].title) \u{00B7} \(starts) \u{203A}", id: place.taskLocalId, leading: false)
                            .offset(x: viewport.width, y: rowY)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
    }

    private func edgeLabel(_ text: String, id: String, leading: Bool) -> some View {
        Button { open(id) } label: {
            Text(text)
                .font(Theme.caption)
                .foregroundStyle(Color(.mutedForeground))
                .lineLimit(1)
                .padding(.horizontal, 9)
                .frame(height: Layout.bar - 4)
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

    private func drawArrows(_ context: inout GraphicsContext) {
        let bars = Dictionary(
            placements.enumerated().map { ($0.element.taskLocalId, ($0.element, rows.row(of: $0.offset))) },
            uniquingKeysWith: { first, _ in first }
        )
        for edge in data.edges {
            guard let from = bars[edge.fromLocalId], let target = bars[edge.toLocalId] else { continue }
            var path = Path()
            let startPoint = CGPoint(x: from.0.left + from.0.width, y: Layout.header + Layout.barTop(from.1) + Layout.bar / 2)
            let endPoint = CGPoint(x: target.0.left - 3, y: Layout.header + Layout.barTop(target.1) + Layout.bar / 2)
            path.move(to: startPoint)
            path.addCurve(
                to: endPoint,
                control1: CGPoint(x: startPoint.x + 16, y: startPoint.y),
                control2: CGPoint(x: endPoint.x - 22, y: endPoint.y)
            )
            // A small open arrowhead where it meets the bar it leads to.
            path.move(to: CGPoint(x: endPoint.x - 6, y: endPoint.y - 4))
            path.addLine(to: endPoint)
            path.addLine(to: CGPoint(x: endPoint.x - 6, y: endPoint.y + 4))
            let style = StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)
            context.stroke(path, with: .color(Color(.mutedForeground)), style: style)
        }
    }
}
