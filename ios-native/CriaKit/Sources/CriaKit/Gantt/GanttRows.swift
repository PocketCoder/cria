import Foundation

/// A section's name above its bars, on a row of its own.
public struct GanttHeading: Equatable, Sendable {
    public let title: String
    /// The top-level tasks in the section that the chart shows.
    public let count: Int
    /// The chart row it takes.
    public let row: Int
}

/// Which chart row each bar sits on once section headings take rows of their own.
public struct GanttRows: Equatable, Sendable {
    /// Node index to chart row.
    private let rows: [Int]
    public let headings: [GanttHeading]

    /// One row per node, no headings.
    public init(count: Int) {
        rows = Array(0..<max(count, 0))
        headings = []
    }

    private init(rows: [Int], headings: [GanttHeading]) {
        self.rows = rows
        self.headings = headings
    }

    public var total: Int { rows.count + headings.count }

    public func row(of index: Int) -> Int { rows.indices.contains(index) ? rows[index] : index }

    /// A drag of `rowOffset` chart rows from the node at `index`, as an offset in nodes: headings do not count.
    public func nodeOffset(from index: Int, rowOffset: Int) -> Int {
        guard rows.indices.contains(index) else { return rowOffset }
        let target = rows[index] + rowOffset
        return (rows.lastIndex { $0 <= target } ?? 0) - index
    }

    /// Groups the nodes under `titles` by the section of each top-level task, subtasks riding with their parent. Tasks
    /// in no section come first with no heading; a section with nothing to show is left out.
    public static func sectioned(
        _ nodes: [GanttNode], sectionOf: [String: Int], titles: [String]
    ) -> (nodes: [GanttNode], rows: GanttRows) {
        var loose: [GanttNode] = []
        var groups: [[GanttNode]] = Array(repeating: [], count: titles.count)
        var current: Int?
        for node in nodes {
            if node.indentLevel == 0 {
                current = sectionOf[node.taskLocalId].flatMap { titles.indices.contains($0) ? $0 : nil }
            }
            if let current { groups[current].append(node) } else { loose.append(node) }
        }
        var ordered = loose
        var rows = Array(0..<loose.count)
        var headings: [GanttHeading] = []
        for (title, group) in zip(titles, groups) where !group.isEmpty {
            headings.append(GanttHeading(
                title: title, count: group.filter { $0.indentLevel == 0 }.count, row: ordered.count + headings.count
            ))
            for node in group {
                rows.append(ordered.count + headings.count)
                ordered.append(node)
            }
        }
        return (ordered, GanttRows(rows: rows, headings: headings))
    }
}

extension DueDates {
    /// `iso` moved by whole days: a timed value keeps its time of day, an all-day one stays all-day.
    public static func shifted(_ iso: String, days: Int, calendar: Calendar = .cria) -> String? {
        if hasTimeOfDay(iso) {
            return parse(iso).flatMap { calendar.date(byAdding: .day, value: days, to: $0) }.map { timedISO($0) }
        }
        return GanttTree.day(fromISO: iso, calendar: calendar).map { GanttTree.iso(fromDay: $0 + days) }
    }
}
