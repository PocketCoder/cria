import Foundation

/// Due-date rules from `src/lib/dateFormat.ts`. All-day values are stored at exactly UTC midnight and keep the
/// day that was picked whatever the timezone; timed values use the local day.
public enum DueDates {
    /// Shared formatters: `ISO8601DateFormatter` is thread-safe, and building one per call made sorting by due date
    /// allocate two per comparison.
    private nonisolated(unsafe) static let plainFormatter = ISO8601DateFormatter()
    private nonisolated(unsafe) static let fractionalFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    /// Parsed values by text. A row parses the same due date several times per render (chip, overdue, spoken label), so
    /// the result is kept; the table is cleared when it grows large rather than tracking age.
    private nonisolated(unsafe) static var parsed: [String: Date?] = [:]
    private static let parsedLock = NSLock()

    public static func parse(_ iso: String) -> Date? {
        parsedLock.lock()
        if let hit = parsed[iso] {
            parsedLock.unlock()
            return hit
        }
        parsedLock.unlock()
        let date = plainFormatter.date(from: iso) ?? fractionalFormatter.date(from: iso)
        parsedLock.lock()
        if parsed.count > 4000 { parsed.removeAll(keepingCapacity: true) }
        parsed[iso] = .some(date)
        parsedLock.unlock()
        return date
    }

    /// True when the value carries a real time of day (anything but exactly UTC midnight).
    public static func hasTimeOfDay(_ iso: String?) -> Bool {
        guard let iso, let date = parse(iso) else { return false }
        return Int((date.timeIntervalSince1970 * 1000).rounded()) % 86_400_000 != 0
    }

    /// The local calendar day (local midnight) a due date falls on.
    public static func calendarDate(_ iso: String, calendar: Calendar = .cria) -> Date? {
        guard let date = parse(iso) else { return nil }
        if hasTimeOfDay(iso) { return calendar.startOfDay(for: date) }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        let parts = utc.dateComponents([.year, .month, .day], from: date)
        return calendar.date(from: parts)
    }

    /// `yyyy-MM-dd` key for day bucketing (Upcoming agenda).
    public static func dayKey(_ iso: String, calendar: Calendar = .cria) -> String? {
        guard let day = calendarDate(iso, calendar: calendar) else { return nil }
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Overdue: a timed value is past when its instant is; an all-day value when its day is before today.
    public static func isOverdue(_ iso: String, now: Date, calendar: Calendar = .cria) -> Bool {
        guard let date = parse(iso) else { return false }
        if hasTimeOfDay(iso) { return date < now }
        guard let day = calendarDate(iso, calendar: calendar) else { return false }
        return day < calendar.startOfDay(for: now)
    }

    /// Due on today's calendar day, timed or all day, whether or not its time has passed (the deadline colour).
    public static func isDueToday(_ iso: String, now: Date, calendar: Calendar = .cria) -> Bool {
        guard let day = calendarDate(iso, calendar: calendar) else { return false }
        return calendar.isDate(day, inSameDayAs: now)
    }

    /// The deadline colour (design system v2): coral once the due day has come, overdue or due today.
    public static func isDeadlinePressing(_ iso: String, now: Date, calendar: Calendar = .cria) -> Bool {
        isOverdue(iso, now: now, calendar: calendar) || isDueToday(iso, now: now, calendar: calendar)
    }

    /// Evening (design system v2's This Evening on Today): a timed value at or after `startHour` (Settings > Dates and
    /// time, 18:00 by default) on its day. All-day values are never evening, and nothing is with the group off (nil).
    public static func isEvening(_ iso: String, calendar: Calendar = .cria, startHour: Int? = CriaRules.current.eveningHour) -> Bool {
        guard let startHour, hasTimeOfDay(iso), let date = parse(iso) else { return false }
        return calendar.component(.hour, from: date) >= startHour
    }

    /// Where This Evening starts unless Settings changes it.
    public static let defaultEveningHour = 18

    /// Compact row label: Today, Tomorrow, Yesterday, a weekday within the coming week, else "d MMM",
    /// with the time appended when one was set.
    /// Far dates and times follow `display` (Settings > Dates and time); "Today" and the weekday names stay words.
    public static func label(_ iso: String, now: Date, calendar: Calendar = .cria, display: DateDisplay = .standard) -> String {
        guard let date = parse(iso) else { return "" }
        let day = dayLabel(iso, now: now, calendar: calendar, display: display)
        return hasTimeOfDay(iso) ? day + " " + timeLabel(date, calendar: calendar, display: display) : day
    }

    /// The day of `label`, without the time.
    static func dayLabel(_ iso: String, now: Date, calendar: Calendar = .cria, display: DateDisplay = .standard) -> String {
        guard let day = calendarDate(iso, calendar: calendar) else { return "" }
        let locale = calendar.locale ?? .current
        switch dayOffset(iso, now: now, calendar: calendar) {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        case .some(2...6): return format(day, "EEEE", calendar: calendar, locale: locale)
        default: return format(day, display.datePattern, calendar: calendar, locale: locale)
        }
    }

    /// Calendar days from today to the value's day: 0 today, 1 tomorrow, -1 yesterday.
    static func dayOffset(_ iso: String, now: Date, calendar: Calendar = .cria) -> Int? {
        guard let day = calendarDate(iso, calendar: calendar) else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: day).day
    }

    /// Full date and time of an instant (reminders, timestamps): "2026-10-11 14:30", "11 Oct 2026 2:30 PM".
    public static func fullLabel(_ date: Date, calendar: Calendar = .cria, display: DateDisplay = .standard) -> String {
        let locale = calendar.locale ?? .current
        let day = display.dateFormat == .automatic ? "d MMM yyyy" : display.datePattern
        let time = format(date, display.timePattern, calendar: calendar, locale: locale)
        return format(date, day, calendar: calendar, locale: locale) + " " + time
    }

    /// Time of day alone, in the user's 12 or 24 hour style: "17:30", "5:30 PM".
    public static func timeLabel(_ date: Date, calendar: Calendar = .cria, display: DateDisplay = .standard) -> String {
        format(date, display.timePattern, calendar: calendar, locale: calendar.locale ?? .current)
    }

    // MARK: Writing

    /// All-day value for the calendar day `date` falls on locally: UTC midnight of that day.
    public static func allDayISO(for date: Date, calendar: Calendar = .cria) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        let midnight = utc.date(from: parts) ?? date
        return plainFormatter.string(from: midnight)
    }

    /// Timed value, written to the second. An instant that lands on UTC midnight (to the second, since the fraction is
    /// dropped) would read back as all-day, so it moves one second.
    public static func timedISO(_ date: Date) -> String {
        let seconds = Int(date.timeIntervalSince1970.rounded(.down))
        let safe = seconds % 86_400 == 0 ? seconds + 1 : seconds
        return plainFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(safe)))
    }

    /// The `Date` a picker should show for a stored value: local midnight of the day for all-day values,
    /// the instant for timed ones.
    public static func pickerDate(_ iso: String, calendar: Calendar = .cria) -> Date? {
        hasTimeOfDay(iso) ? parse(iso) : calendarDate(iso, calendar: calendar)
    }

    /// Formatters by pattern, locale and zone: building a `DateFormatter` costs far more than formatting with one, and
    /// every visible row used to build one per label.
    private nonisolated(unsafe) static var formatters: [String: DateFormatter] = [:]
    private static let formattersLock = NSLock()

    private static func format(_ date: Date, _ pattern: String, calendar: Calendar, locale: Locale) -> String {
        let key = "\(pattern)|\(locale.identifier)|\(calendar.identifier)|\(calendar.timeZone.identifier)"
        formattersLock.lock()
        defer { formattersLock.unlock() }
        let formatter: DateFormatter
        if let cached = formatters[key] {
            formatter = cached
        } else {
            formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.locale = locale
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = pattern
            formatters[key] = formatter
        }
        return formatter.string(from: date)
    }
}

/// How dates and times are written, from the Settings > Dates and time choices.
public struct DateDisplay: Equatable, Sendable {
    public var dateFormat: DateFormatPreference
    public var timeFormat: TimeFormatPreference

    public static let standard = DateDisplay()

    public init(dateFormat: DateFormatPreference = .automatic, timeFormat: TimeFormatPreference = .h24) {
        self.dateFormat = dateFormat
        self.timeFormat = timeFormat
    }

    /// DateFormatter pattern for a calendar day.
    var datePattern: String {
        switch dateFormat {
        case .automatic: "d MMM"
        case .iso: "yyyy-MM-dd"
        case .american: "MM/dd/yyyy"
        case .european: "dd/MM/yyyy"
        }
    }

    var timePattern: String {
        timeFormat == .h12 ? "h:mm a" : "HH:mm"
    }
}

extension Calendar {
    /// The calendar for all date maths: Gregorian, in the device's time zone, locale and first weekday. Stored and
    /// server dates are Gregorian, so moving components through the device calendar (Buddhist in Thailand, Japanese
    /// imperial, Hebrew) put dates hundreds of years out and could index past twelve months.
    public static var cria: Calendar {
        let device = Calendar.current
        guard device.identifier != .gregorian else { return device }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = device.timeZone
        calendar.locale = device.locale
        calendar.firstWeekday = device.firstWeekday
        calendar.minimumDaysInFirstWeek = device.minimumDaysInFirstWeek
        return calendar
    }
}
