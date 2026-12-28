import Foundation

// Todoist-style date and repeat words, read only with the expanded syntax on (see `QuickAddExpanded.swift`), so the
// default parse stays word for word with Vikunja-web's Quick Add Magic:
//
// - `tod`, `tom`, `tmrw` (whole words, lower case only, so "Call Tom" stays a title), `yesterday` and `next weekend`.
// - `in 30 minutes`, `in 2 years` ("+3 days" is not read: `+` is the project or assignee prefix).
// - A time without "at": `5pm`, `5:30 pm`, `noon`, `midnight` (a bare `17:30` stays text, it is too often a number).
// - A part of the day right after a date: `tomorrow morning` (09:00), `friday in the evening` (18:00); afternoon is
//   14:00 and night 21:00, as the date sheet reads them.
// - `next friday` is that weekday in the following Monday-to-Sunday week, as the date sheet and Todoist read it.
// - `every monday`, `every other friday`: a 7 or 14 day repeat, with the due date on the next such day. `every other
//   week` (or day, month, year) doubles the unit. Vikunja cannot store a set of weekdays ("every weekday",
//   "every mon, fri") or an nth weekday ("every 3rd friday"), so those are not read.

private let unitWords = "(minutes?|mins?|hours?|days?|weeks?|months?|years?)"
private let partOfDayHours = ["morning": 9, "afternoon": 14, "evening": 18, "night": 21]
private let weekdayWords = "(?:monday|mon|tuesday|tue|wednesday|wed|thursday|thu|friday|fri|saturday|sat|sunday|sun)"

/// `tod`, `tom`, `tmrw`, `yesterday` and `next weekend`.
func expandedKeywordDate(_ text: NSString, _ context: QuickAddDateContext) -> (found: QuickAddFoundDate, range: NSRange)? {
    let weekend = context.rules.weekendOffset(from: context.today, calendar: context.calendar)
    let words: [(String, Int)] = [("tod", 0), ("tom", 1), ("tmrw", 1), ("yesterday", -1), ("next weekend", weekend + 7)]
    for (word, offset) in words {
        let pattern = "(^| )(" + word + ")(?=$| )"
        if let match = quickAddFirstMatch(pattern, in: text, caseInsensitive: word.count > 4) {
            return (QuickAddFoundDate(date: context.day(offset: offset)), match.range(at: 2))
        }
    }
    return nil
}

/// `in 30 minutes`, `in 2 years`: the units Vikunja-web's "in N" lacks, and the ones it has.
func expandedRelativeDate(_ text: NSString, _ context: QuickAddDateContext) -> (found: QuickAddFoundDate, range: NSRange)? {
    let pattern = #"(?:^| )(in ([0-9]+) "# + unitWords + ")(?=$| )"
    guard let match = quickAddFirstMatch(pattern, in: text),
          let amount = Int(text.substring(with: match.range(at: 2))), amount <= 100_000 else { return nil }
    let unit = text.substring(with: match.range(at: 3)).lowercased()
    let component: Calendar.Component
    var value = amount
    switch unit.prefix(2) {
    case "mi": component = .minute
    case "ho": component = .hour
    case "da": component = .day
    case "we": component = .day; value = amount * 7
    case "mo": component = .month
    default: component = .year
    }
    guard let date = context.calendar.date(byAdding: component, value: value, to: context.now) else { return nil }
    let timed = component == .minute || component == .hour
    return (QuickAddFoundDate(date: timed ? date : context.calendar.startOfDay(for: date), timed: timed), match.range(at: 1))
}

/// `5pm`, `5:30 pm`, `noon`, `at midnight`: a time with no "at" before it, or a named one.
func expandedTime(_ text: NSString) -> QuickAddTimeMatch? {
    if let match = quickAddFirstMatch(#"(?:^| )((?:at |@ )?(noon|midnight))(?=$| )"#, in: text) {
        let hour = text.substring(with: match.range(at: 2)).lowercased() == "noon" ? 12 : 0
        return QuickAddTimeMatch(range: match.range(at: 1), hour: hour, minute: 0)
    }
    let pattern = #"(?:^| )(([0-9][0-9]?)(?::([0-9][0-9]))? ?([ap])m)(?=$| )"#
    guard let match = quickAddFirstMatch(pattern, in: text), var hour = Int(text.substring(with: match.range(at: 2))),
          (1...12).contains(hour) else { return nil }
    let minute = match.range(at: 3).location == NSNotFound ? 0 : Int(text.substring(with: match.range(at: 3))) ?? 60
    guard minute < 60 else { return nil }
    hour = hour % 12 + (text.substring(with: match.range(at: 4)).lowercased() == "p" ? 12 : 0)
    return QuickAddTimeMatch(range: match.range(at: 1), hour: hour, minute: minute)
}

/// `morning`, `in the evening` straight after the date phrase ending at `end`: the hour and the words' range.
func expandedPartOfDay(_ text: NSString, after end: Int) -> (hour: Int, range: NSRange)? {
    let rest = NSString(string: text.substring(from: end))
    guard let match = quickAddFirstMatch(#"^ ((?:in the )?(morning|afternoon|evening|night))(?=$| )"#, in: rest),
          let hour = partOfDayHours[rest.substring(with: match.range(at: 2)).lowercased()] else { return nil }
    let words = match.range(at: 1)
    return (hour, NSRange(location: end + words.location, length: words.length))
}

/// Cuts `every [other] <weekday>`'s repeat words, leaving the weekday for the date step, or `every other <unit>`.
func expandedCutRepeat(from work: inout QuickAddWorkingText) -> QuickAddRepeat? {
    let text = work.current
    let weekday = #"(?:^| )((?:every|each) (other )?)(?="# + weekdayWords + "(?:$| ))"
    if let match = quickAddFirstMatch(weekday, in: text) {
        let repeats = QuickAddRepeat(after: match.range(at: 2).location == NSNotFound ? 604_800 : 1_209_600, mode: 0)
        work.remove(match.range(at: 1), as: .recurrence(repeatAfter: repeats.after, repeatMode: repeats.mode))
        return repeats
    }
    let other = #"(?:^| )((?:every|each) other (hour|day|week|month|year))(?=$| )"#
    guard let match = quickAddFirstMatch(other, in: text),
          let repeats = quickAddRepeat(amount: 2, unit: text.substring(with: match.range(at: 2)).lowercased()) else { return nil }
    work.remove(match.range(at: 1), as: .recurrence(repeatAfter: repeats.after, repeatMode: repeats.mode))
    return repeats
}
