import Foundation

/// How much time the Gantt fits on screen: single days, weeks, or months at a glance.
public enum GanttZoom: String, CaseIterable, Sendable {
    case days, weeks, months

    public var title: String {
        switch self {
        case .days: "Days"
        case .weeks: "Weeks"
        case .months: "Months"
        }
    }

    /// Points per day. The Mac's day columns are wider (`wideDays`).
    public func dayWidth(wideDays: Bool) -> Double {
        switch self {
        case .days: wideDays ? 56 : GanttMetrics.dayWidth
        case .weeks: GanttMetrics.weekZoomDayWidth
        case .months: GanttMetrics.monthZoomDayWidth
        }
    }

    /// The least the chart covers, so it fills the screen however narrow its days are.
    public var minimumDays: Int {
        switch self {
        case .days: 42
        case .weeks: 120
        case .months: 400
        }
    }

    /// Whether the header numbers the first day of each week rather than every day.
    public var isWeekly: Bool { self != .days }
}
