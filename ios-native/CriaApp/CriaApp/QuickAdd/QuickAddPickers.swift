import CriaKit
import SwiftUI

/// Fields a picker can set over what the typed line parses to. Once picked, the typed token no longer changes it.
enum QuickAddField: Hashable {
    case due, priority, project
}

/// The sheets quick add opens over itself.
enum QuickAddPickerSheet: String, Identifiable {
    case date, when, labels, reminder
    var id: String { rawValue }
}

/// The When chip (design v2), once set: the day to start, a marigold calendar, as on the open task card.
struct QuickAddWhenChip: View {
    let whenISO: String
    let onTap: () -> Void
    @Environment(\.dateDisplay) private var dateDisplay

    var body: some View {
        Button(action: onTap) {
            CriaChip(
                text: DueDates.label(whenISO, now: Date(), display: dateDisplay), systemImage: TaskSymbol.when,
                tint: Color(.warningText)
            )
            .touchExpanded(vertical: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("When, \(DueDates.label(whenISO, now: Date()))")
    }
}

/// The Deadline chip, once set: a flag, red once it is today or past. Tapping opens the date sheet.
struct QuickAddDateChip: View {
    let dueISO: String
    let onTap: () -> Void
    @Environment(\.dateDisplay) private var dateDisplay

    var body: some View {
        Button(action: onTap) {
            CriaChip(
                text: DueDates.label(dueISO, now: Date(), display: dateDisplay), systemImage: "flag",
                tint: DueDates.isDeadlinePressing(dueISO, now: Date()) ? Color(.destructive) : Color(.foreground)
            )
            .touchExpanded(vertical: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Deadline, \(DueDates.label(dueISO, now: Date()))")
    }
}

/// An icon in the bar under the iPhone card. 40 wide and 44 tall, as on the open task card, so that every field fits
/// the narrowest iPhone.
struct QuickAddBarIcon: View {
    let systemImage: String

    var body: some View {
        Image(systemName: systemImage)
            .font(.body)
            .foregroundStyle(Color(.mutedForeground))
            .frame(width: 40, height: 44)
            .contentShape(Rectangle())
    }
}

/// The reminder chip. The options relative to the due date are greyed out until the task has one.
struct QuickAddReminderMenu: View {
    @Binding var reminders: [QuickAddReminder]
    let hasDueDate: Bool
    /// The iPhone card's bar: a bare icon in place of the chip.
    var asIcon = false
    let onCustom: () -> Void
    /// The chip's colour with no reminder set (the Mac panel greys unset chips); nil keeps coral.
    var unsetTint: Color?
    /// The chip's text with no reminder set.
    var emptyTitle = "Remind"
    /// The chip's colour once a reminder is set (the Mac panel's accent); nil keeps coral.
    var setTint: Color?
    @Environment(\.dateDisplay) private var dateDisplay

    @Environment(\.preferences) private var preferences

    private var presets: [(title: String, reminder: QuickAddReminder)] {
        [
            ("At the deadline", .beforeDue(seconds: 0)), ("1 hour before", .beforeDue(seconds: 3_600)),
            ("Day before, \(Self.time(preferences.custom.dayReminderMinute, display: dateDisplay))", .daysBeforeDue(days: 1, minute: nil))
        ]
    }

    var body: some View {
        Menu {
            Section {
                ForEach(presets, id: \.reminder) { preset in
                    Toggle(preset.title, isOn: binding(for: preset.reminder))
                        .disabled(!hasDueDate)
                }
            } header: {
                if !hasDueDate { Text("Set a date to remind before it") }
            }
            Button("Custom…", systemImage: "clock") { onCustom() }
            if !reminders.isEmpty {
                Button("Remove reminders", systemImage: "bell.slash", role: .destructive) { reminders = [] }
            }
        } label: {
            if asIcon {
                QuickAddBarIcon(systemImage: "bell")
            } else {
                CriaChip(text: chipText, systemImage: reminders.isEmpty ? "bell" : "bell.fill",
                         tint: reminders.isEmpty ? (unsetTint ?? Color(.mutedForeground)) : (setTint ?? Color(.primary)))
                    .touchExpanded(vertical: 6)
            }
        }
        .macChipMenu()
        .accessibilityLabel("Reminders")
    }

    private func binding(for reminder: QuickAddReminder) -> Binding<Bool> {
        Binding(
            get: { reminders.contains(reminder) },
            set: { isOn in
                reminders.removeAll { $0 == reminder }
                if isOn { reminders.append(reminder) }
            }
        )
    }

    private var chipText: String {
        guard reminders.count == 1, let only = reminders.first else {
            return reminders.isEmpty ? emptyTitle : "\(reminders.count) reminders"
        }
        switch only {
        case .beforeDue(let seconds):
            return seconds == 0 ? "At the deadline" : "\(ReminderText.span(seconds: seconds)) before"
        case .atTime(let iso):
            guard let date = DueDates.parse(iso) else { return "Remind" }
            return DueDates.fullLabel(date, display: dateDisplay)
        case .daysBeforeDue(let days, let minute):
            let time = Self.time(minute ?? preferences.custom.dayReminderMinute, display: dateDisplay)
            return "\(days == 1 ? "Day" : "\(days) days") before, \(time)"
        case .atTimeOfDay(let minute):
            return "At \(Self.time(minute, display: dateDisplay))"
        }
    }

    /// "09:00" (or "9:00 AM") for a time of day in minutes after midnight.
    static func time(_ minute: Int, display: DateDisplay) -> String {
        let date = Calendar.cria.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date()
        return DueDates.timeLabel(date, display: display)
    }
}

/// A date (graphical calendar) with an optional time, for the due date and custom reminders.
struct QuickAddDateTimeSheet: View {
    let title: String
    let initial: Date
    /// When false the time is always set (a reminder needs one).
    var timeIsOptional = true
    var initiallyTimed = false
    /// A reminder in the past would never fire.
    var requiresFuture = false
    let onDone: (_ date: Date, _ timed: Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()
    @State private var hasTime = false

    private var isTimed: Bool { hasTime || !timeIsOptional }

    var body: some View { sheetContent.macSheetFrame(width: 420, height: 520) }

    @ViewBuilder private var sheetContent: some View {
        NavigationStack {
            Form {
                #if os(macOS)
                // AppKit's graphical picker is a clipped mini calendar: the Cria grid instead.
                CriaCalendar(selection: $date)
                    .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
                #else
                DatePicker(title, selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                #endif
                if timeIsOptional {
                    Toggle("Time", isOn: $hasTime.animation(Motion.isReduced ? nil : .default))
                }
                if isTimed {
                    DatePicker("Time", selection: $date, displayedComponents: .hourAndMinute)
                }
                if requiresFuture && date <= Date() {
                    Text("Pick a future time").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                }
            }
            #if os(macOS)
            .criaSurface()
            #endif
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") {
                        onDone(date, isTimed)
                        dismiss()
                    }
                    .disabled(requiresFuture && date <= Date())
                }
            }
        }
        .onAppear {
            date = initial
            hasTime = initiallyTimed
        }
    }
}

/// The sheet quick add opens for a picker: the due date, labels or a custom reminder.
struct QuickAddPickerSheetView: View {
    let which: QuickAddPickerSheet
    let services: AppServices
    let dueISO: String
    @Binding var labelTitles: [String]
    @Binding var reminders: [QuickAddReminder]
    let onDue: (String) -> Void
    var whenISO = ""
    var onWhen: (String) -> Void = { _ in }

    var body: some View {
        switch which {
        case .date:
            DateSheet(title: "Deadline", iso: dueISO.isEmpty ? nil : dueISO) { iso, _ in onDue(iso) }
        case .when:
            DateSheet(title: "When", iso: whenISO.isEmpty ? nil : whenISO) { iso, _ in onWhen(iso) }
        case .labels:
            QuickAddLabelPicker(services: services, selected: $labelTitles)
        case .reminder:
            QuickAddDateTimeSheet(
                title: "Remind at", initial: reminderStart, timeIsOptional: false, requiresFuture: true
            ) { date, _ in
                let reminder = QuickAddReminder.atTime(DueDates.timedISO(date))
                if !reminders.contains(reminder) { reminders.append(reminder) }
            }
        }
    }

    /// An hour before a timed due date when that is still ahead, else the next whole hour.
    private var reminderStart: Date {
        let now = Date()
        if DueDates.hasTimeOfDay(dueISO), let due = DueDates.parse(dueISO), due.addingTimeInterval(-3600) > now {
            return due.addingTimeInterval(-3600)
        }
        return Calendar.cria.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
    }
}
