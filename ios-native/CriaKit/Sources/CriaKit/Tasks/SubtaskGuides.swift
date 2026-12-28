import Foundation

/// The lines a nested row draws under its ancestors' rings, so a parent and its subtasks are joined by one unbroken line
/// that stops at the last subtask.
public struct SubtaskGuides: Equatable, Sendable {
    /// Levels whose line runs the full height of the row, because that ancestor has another subtask further down.
    public var through: [Int]
    /// The row is its parent's last subtask: the parent's line stops at this row's ring.
    public var endsAtRow: Bool
    /// The row's own subtasks follow, so a line starts under its ring.
    public var startsBelow: Bool

    public init(through: [Int] = [], endsAtRow: Bool = false, startsBelow: Bool = false) {
        self.through = through
        self.endsAtRow = endsAtRow
        self.startsBelow = startsBelow
    }

    /// The lines of each row in a list, from the rows' depths in display order.
    public static func lines(depths: [Int]) -> [SubtaskGuides] {
        var result: [SubtaskGuides] = []
        // Read from the bottom up: the depths still to come below the row, before anything shallower cuts them off.
        var below: Set<Int> = []
        for depth in depths.reversed() {
            result.append(SubtaskGuides(
                through: (0..<max(depth, 0)).filter { below.contains($0 + 1) },
                endsAtRow: depth > 0 && !below.contains(depth),
                startsBelow: below.contains(depth + 1)
            ))
            below = below.filter { $0 < depth }
            below.insert(depth)
        }
        return result.reversed()
    }
}
