import Foundation

public enum ReminderText {
    /// "1 day", "2 hours", "90 min": the largest whole unit that divides the span evenly.
    public static func span(seconds: Int) -> String {
        let total = abs(seconds)
        for (unit, length) in [("day", 86_400), ("hour", 3_600)] where total >= length && total % length == 0 {
            let count = total / length
            return "\(count) \(unit)\(count == 1 ? "" : "s")"
        }
        return "\(total / 60) min"
    }

    /// The server's anchor as the app words it: the due date is the deadline everywhere.
    private static func name(of anchor: String) -> String {
        anchor == "due_date" ? "deadline" : anchor.replacingOccurrences(of: "_", with: " ")
    }

    /// "at deadline", "1 day before deadline", "30 min after start date".
    public static func relative(period: Int, anchor: String) -> String {
        let name = name(of: anchor)
        if period == 0 { return "at \(name)" }
        return "\(span(seconds: period)) \(period < 0 ? "before" : "after") \(name)"
    }

    /// "1 day before deadline at 09:00": a reminder that fires on an earlier day at its own time of day, as day-based
    /// reminders do. Nil for any other, which `relative` describes.
    public static func dayBased(
        period: Int, anchor: String, fires: Date, calendar: Calendar = .cria, display: DateDisplay = .standard
    ) -> String? {
        guard period < 0, period % 86_400 != 0 else { return nil }
        let base = fires.addingTimeInterval(TimeInterval(-period))
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: fires), to: calendar.startOfDay(for: base)).day ?? 0
        guard days >= 1 else { return nil }
        let name = name(of: anchor)
        return "\(days) day\(days == 1 ? "" : "s") before \(name) at \(DueDates.timeLabel(fires, calendar: calendar, display: display))"
    }
}
