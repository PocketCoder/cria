import Foundation

/// The due and start dates while the Dates sheet edits them. The start is never after the due day.
public struct TaskDatesDraft: Equatable, Sendable {
    public enum Field: String, Sendable, CaseIterable {
        case due, start
    }

    /// A calendar day with an optional time, of which only the hour and minute count.
    public struct Entry: Equatable, Sendable {
        public var day: Date?
        public var time: Date?

        public init(iso: String?) {
            guard let iso, let date = DueDates.pickerDate(iso) else { return }
            day = date
            if DueDates.hasTimeOfDay(iso) { time = date }
        }

        /// The value to store: the day, with the time when one is set. Empty with no day, which clears the date.
        public func iso(calendar: Calendar = .cria) -> String {
            guard let day else { return "" }
            guard let time else { return DueDates.allDayISO(for: day, calendar: calendar) }
            let parts = calendar.dateComponents([.hour, .minute], from: time)
            let timed = calendar.date(bySettingHour: parts.hour ?? 9, minute: parts.minute ?? 0, second: 0, of: day) ?? day
            return DueDates.timedISO(timed)
        }
    }

    public var due: Entry
    public var start: Entry

    public init(due: String?, start: String? = nil) {
        self.due = Entry(iso: due)
        self.start = Entry(iso: start)
    }

    public subscript(field: Field) -> Entry {
        get { field == .due ? due : start }
        set { if field == .due { due = newValue } else { start = newValue } }
    }

    /// Whether `day` can be picked: a start has to be on or before the due day.
    public func allows(_ day: Date, for field: Field, calendar: Calendar = .cria) -> Bool {
        guard field == .start, let dueDay = due.day else { return true }
        return calendar.startOfDay(for: day) <= calendar.startOfDay(for: dueDay)
    }

    /// Sets a day. A due date moved to before the start clears the start.
    public mutating func setDay(_ day: Date, for field: Field, calendar: Calendar = .cria) {
        guard allows(day, for: field, calendar: calendar) else { return }
        self[field].day = day
        if field == .due, let startDay = start.day, !allows(startDay, for: .start, calendar: calendar) {
            start = Entry(iso: nil)
        }
    }

    public mutating func clear(_ field: Field) {
        self[field] = Entry(iso: nil)
    }
}
