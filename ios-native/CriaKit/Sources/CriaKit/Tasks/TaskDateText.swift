import Foundation

/// A task's dates in words. The due date decides the day a task falls under in Today and Upcoming, so its text always
/// says "Due"; the start date is an extra and says "Starts".
public enum TaskDateText {
    /// "Due tomorrow, 09:00", "Due Friday", "Due today, 09:00 to 10:00" (an end later the same day), "Overdue, yesterday"
    /// once its day has passed. A done task is never overdue.
    public static func due(
        _ iso: String, end: String? = nil, done: Bool = false, now: Date, calendar: Calendar = .cria, display: DateDisplay = .standard
    ) -> String {
        guard let offset = DueDates.dayOffset(iso, now: now, calendar: calendar) else { return "" }
        let day = spokenDay(iso, now: now, calendar: calendar, display: display)
        if offset < 0, !done { return "Overdue, \(day)" }
        guard DueDates.hasTimeOfDay(iso), let date = DueDates.parse(iso) else { return "Due \(day)" }
        let text = "Due \(day), \(DueDates.timeLabel(date, calendar: calendar, display: display))"
        guard let end, endsSameDay(due: iso, end: end, calendar: calendar), let finish = DueDates.parse(end) else { return text }
        return "\(text) to \(DueDates.timeLabel(finish, calendar: calendar, display: display))"
    }

    /// "Starts Friday", "Starts tomorrow, 09:00", or "Started" once its day has passed.
    public static func start(
        _ iso: String, now: Date, calendar: Calendar = .cria, display: DateDisplay = .standard
    ) -> String {
        guard let offset = DueDates.dayOffset(iso, now: now, calendar: calendar) else { return "" }
        if offset < 0 { return "Started" }
        let day = spokenDay(iso, now: now, calendar: calendar, display: display)
        guard DueDates.hasTimeOfDay(iso), let date = DueDates.parse(iso) else { return "Starts \(day)" }
        return "Starts \(day), \(DueDates.timeLabel(date, calendar: calendar, display: display))"
    }

    /// A date beside its own title: "Tomorrow, 09:00".
    public static func value(_ iso: String, now: Date, calendar: Calendar = .cria, display: DateDisplay = .standard) -> String {
        let day = DueDates.dayLabel(iso, now: now, calendar: calendar, display: display)
        guard DueDates.hasTimeOfDay(iso), let date = DueDates.parse(iso) else { return day }
        return "\(day), \(DueDates.timeLabel(date, calendar: calendar, display: display))"
    }

    /// A start on the day the task is due says nothing the due date has not.
    public static func showsStart(_ start: String?, due: String?, calendar: Calendar = .cria) -> Bool {
        guard let start, let startDay = DueDates.calendarDate(start, calendar: calendar) else { return false }
        return due.flatMap { DueDates.calendarDate($0, calendar: calendar) } != startDay
    }

    /// Every date a task has, for one row: "Due Friday · Starts tomorrow", or "None".
    public static func summary(
        due: String?, start: String?, end: String?, done: Bool = false, now: Date, calendar: Calendar = .cria,
        display: DateDisplay = .standard
    ) -> String {
        var parts: [String] = []
        var endIsShown = false
        if let due, !due.isEmpty {
            parts.append(self.due(due, end: end, done: done, now: now, calendar: calendar, display: display))
            // An overdue text has no times in it.
            let isPlain = done || (DueDates.dayOffset(due, now: now, calendar: calendar) ?? 0) >= 0
            endIsShown = isPlain && end.map { endsSameDay(due: due, end: $0, calendar: calendar) } ?? false
        }
        if let start, showsStart(start, due: due, calendar: calendar) {
            parts.append(self.start(start, now: now, calendar: calendar, display: display))
        }
        if let end, !end.isEmpty, !endIsShown {
            parts.append("Ends \(spokenDay(end, now: now, calendar: calendar, display: display))")
        }
        return parts.isEmpty ? "None" : parts.joined(separator: " · ")
    }

    /// Where a task with this due date shows, as the Dates sheet tells it. Follows `SmartViewGrouping`.
    public static func placement(
        due: String?, now: Date, calendar: Calendar = .cria, display: DateDisplay = .standard,
        eveningHour: Int? = CriaRules.current.eveningHour
    ) -> String {
        guard let due, let offset = DueDates.dayOffset(due, now: now, calendar: calendar) else {
            return "Without a due date, it won't appear in Today or Upcoming."
        }
        if offset < 0 { return "Appears in Today under Overdue." }
        if offset > 0 { return "Appears in Upcoming under \(DueDates.dayLabel(due, now: now, calendar: calendar, display: display))." }
        return DueDates.isEvening(due, calendar: calendar, startHour: eveningHour)
            ? "Appears in Today under This Evening." : "Appears in Today."
    }

    /// A timed end later on the day of a timed due date.
    private static func endsSameDay(due: String, end: String, calendar: Calendar) -> Bool {
        guard DueDates.hasTimeOfDay(due), DueDates.hasTimeOfDay(end), let from = DueDates.parse(due), let until = DueDates.parse(end)
        else { return false }
        return until > from && calendar.isDate(from, inSameDayAs: until)
    }

    /// The day inside a sentence: "today", "tomorrow" and "yesterday" lose their capital; weekdays and dates keep theirs.
    private static func spokenDay(_ iso: String, now: Date, calendar: Calendar, display: DateDisplay) -> String {
        let label = DueDates.dayLabel(iso, now: now, calendar: calendar, display: display)
        let isNear = (-1...1).contains(DueDates.dayOffset(iso, now: now, calendar: calendar) ?? 2)
        return isNear ? label.lowercased() : label
    }
}

extension TaskRecord {
    /// The due chip's text; nil with no due date.
    public func dueText(now: Date = Date(), display: DateDisplay) -> String? {
        guard let dueDate, !dueDate.isEmpty else { return nil }
        return TaskDateText.due(dueDate, end: endDate, done: done, now: now, display: display)
    }

    /// The start chip's text; nil when there is nothing to add to the due date, or the task is done.
    public func startText(now: Date = Date(), display: DateDisplay) -> String? {
        guard !done, let startDate, TaskDateText.showsStart(startDate, due: dueDate) else { return nil }
        return TaskDateText.start(startDate, now: now, display: display)
    }
}
