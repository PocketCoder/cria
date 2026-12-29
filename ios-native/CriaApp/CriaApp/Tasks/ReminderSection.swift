import CriaKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import UserNotifications

/// The reminder presets relative to the due date, shared by the Reminders section and the inspector's Add menu.
let reminderPresets: [(title: String, period: Int)] = [
    ("When it's due", 0), ("5 minutes before", -300), ("1 hour before", -3600)
]

/// The due date, its repeat and the reminders, together. Reminders ride the task update, so each change is queued
/// like any edit. TaskDetailView observes the reminders, shows failures and presents the date sheet, so none of
/// them hangs off a lazily created row. The pickers for a custom reminder show only after "Pick a date and time…" in the Add menu.
struct ReminderSection: View {
    @Environment(\.dateDisplay) private var dateDisplay
    @Environment(\.preferences) private var preferences
    @Environment(\.scenePhase) private var scenePhase
    let services: AppServices
    let task: TaskRecord
    let reminders: [ReminderRecord]
    let state: TaskDetailPresentation
    /// Repeat gets its row once the task has a date or a repeat, or its Add chip was tapped.
    var showsRepeat = true
    let onPickDate: (TaskDateField) -> Void
    let apply: (TaskPatch) -> Void
    let onCustomRepeat: () -> Void
    @State private var custom: Date?
    @State private var permission: UNAuthorizationStatus?

    var body: some View {
        Section(Self.sectionTitle) {
            #if os(macOS)
            // The inspector's field box has the due date and repeat; this section keeps the reminders.
            if task.dueDate != nil && !task.done { postponeMenu }
            #else
            if hasDates {
                dateRow("Due", TaskSymbol.due, task.dueDate, .due)
                dateRow("Starts", TaskSymbol.start, task.startDate, .start)
                // An end belongs to a span, so it is offered once there is a start.
                if Self.isSet(task.startDate) || Self.isSet(task.endDate) { dateRow("Ends", "calendar", task.endDate, .end) }
            }
            if !(task.dueDate ?? "").isEmpty && !task.done { postponeMenu }
            if showsRepeat {
                RepeatRow(task: task, apply: apply, onCustom: onCustomRepeat)
            }
            #endif
            // Position as identity: two reminders can read the same ("1 day before it's due" twice).
            ForEach(Array(reminders.enumerated()), id: \.offset) { _, reminder in
                ReminderRow(services: services, taskLocalId: task.localId, reminder: reminder, state: state)
            }
            if !reminders.isEmpty && (permission?.allowsDelivery == false || !preferences.notificationsEnabled) { notificationWarning }
            // The Add row is always here, so it carries the read. Again on coming back from Settings, so the warning
            // clears once notifications are allowed.
            Group {
                if let custom {
                    customRows(custom)
                } else {
                    addMenu
                }
            }
            .task(id: scenePhase) { permission = await NotificationPermission.status() }
        }
    }

    private var hasDates: Bool { [task.dueDate, task.startDate, task.endDate].contains(where: Self.isSet) }

    private static func isSet(_ iso: String?) -> Bool { !(iso ?? "").isEmpty }

    /// One date, by name; a tap opens its sheet. Due is red once today or past.
    private func dateRow(_ title: String, _ symbol: String, _ iso: String?, _ field: TaskDateField) -> some View {
        let value = iso.flatMap { $0.isEmpty ? nil : TaskDateText.value($0, now: Date(), display: dateDisplay) }
        let pressing = field == .due && !task.done && iso.map { DueDates.isDeadlinePressing($0, now: Date()) } == true
        return Button { onPickDate(field) } label: {
            HStack {
                Label(title, systemImage: symbol).foregroundStyle(Color(.foreground))
                Spacer()
                Text(value ?? "Add").foregroundStyle(pressing ? Color(.destructive) : Color(.primary)).lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityValue(value ?? "None")
    }

    #if os(macOS)
    private static var sectionTitle: LocalizedStringKey { "Reminders" }
    #else
    private static var sectionTitle: LocalizedStringKey { "Dates & reminders" }
    #endif

    /// Reminders are stored on the server either way, but this phone only alerts when the OS and Cria's switch allow it.
    #if os(macOS)
    private static let deviceName = "Mac"
    #else
    private static let deviceName = "iPhone"
    #endif

    private var notificationWarning: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color(.warning)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(warningText).font(Theme.caption)
                Button(canAsk ? "Allow notifications" : "Open notification settings") {
                    if canAsk { askForPermission() } else { ExternalLink.openNotificationSettings() }
                }
                .font(Theme.chip)
                .macPointer()
            }
        }
        // Borderless, or a tap anywhere in the row would run the button.
        .buttonStyle(.borderless)
    }

    /// Nobody has answered the system's prompt yet, so Cria can still show it.
    private var canAsk: Bool { permission == .notDetermined && preferences.notificationsEnabled }

    private var warningText: String {
        if canAsk { return "Cria needs your permission before reminders can alert you on this \(Self.deviceName)." }
        return permission == .denied
            ? "Notifications are off for Cria on this \(Self.deviceName), so reminders will not alert you."
            : "Notifications are switched off in Cria, so reminders will not alert you."
    }

    private func askForPermission() {
        Task {
            await NotificationPermission.askForReminder()
            permission = await NotificationPermission.status()
        }
    }

    /// Moves the due date on by a preset. Interval presets count from the later of the due date and today; a due
    /// time is kept. The reminders stay as they are.
    private var postponeMenu: some View {
        Menu {
            ForEach(DeferPreset.allCases, id: \.self) { preset in
                Button { postpone(preset) } label: {
                    Text(preset.title)
                    Text(DueDates.label(preset.dueDate(from: task.dueDate), now: Date(), display: dateDisplay))
                }
            }
        } label: {
            Label("Postpone", systemImage: "arrow.uturn.forward").foregroundStyle(Color(.primary))
        }
    }

    private func postpone(_ preset: DeferPreset) {
        var patch = TaskPatch()
        patch.dueDate = preset.dueDate(from: task.dueDate)
        state.attempt { _ = try services.store.updateTask(localId: task.localId, patch: patch) }
    }

    private var addMenu: some View {
        Menu {
            if let due = task.dueDate {
                Section {
                    presetButtons
                } header: {
                    Text(DueDates.hasTimeOfDay(due)
                        ? "Remind me before it's due" : "Remind me before it's due (no time set, so midnight)")
                }
            }
            Section("Remind me at a set time") {
                Button("In one hour") { add(ReminderInput(triggerAt: DueDates.timedISO(Date().addingTimeInterval(3600)))) }
                Button("Pick a date and time…", systemImage: "clock") { custom = defaultCustomDate }
            }
            Button("Before or after a date…", systemImage: "calendar.badge.clock") { state.addingRelativeReminder = true }
        } label: {
            Label("Add reminder", systemImage: "bell.badge").foregroundStyle(Color(.primary))
        }
    }

    @ViewBuilder
    private func customRows(_ date: Date) -> some View {
        let isPast = date <= Date()
        DatePicker(selection: Binding(get: { date }, set: { custom = $0 })) {
            Label("Remind at", systemImage: "clock")
        }
        HStack {
            Button("Cancel") { custom = nil }.macPointer()
            Spacer()
            if isPast {
                Text("Pick a future time").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
            Button("Add") {
                guard date > Date() else { return }
                add(ReminderInput(triggerAt: DueDates.timedISO(date)))
                custom = nil
            }
            .fontWeight(.semibold)
            .disabled(isPast)
            .macPointer()
        }
        // Borderless, or a tap anywhere in the row would run both buttons.
        .buttonStyle(.borderless)
    }

    /// An hour before the due date when that is still ahead, else the next whole hour.
    private var defaultCustomDate: Date {
        let now = Date()
        if let iso = task.dueDate, let due = DueDates.pickerDate(iso) {
            let before = due.addingTimeInterval(-3600)
            if before > now { return before }
        }
        return Calendar.cria.dateInterval(of: .hour, for: now)?.end ?? now.addingTimeInterval(3600)
    }

    @ViewBuilder private var presetButtons: some View {
        ForEach(reminderPresets, id: \.period) { preset in
            Button { add(ReminderInput(period: preset.period, relativeTo: .dueDate)) } label: {
                Text(preset.title)
                if let when = presetTime(preset.period) { Text(when) }
            }
        }
        // The day before at the time set in Settings > Dates and time, not 24 hours before.
        if let dayBefore = QuickAddReminder.daysBeforeDue(days: 1, minute: nil).input(dueDate: task.dueDate),
           let period = dayBefore.period {
            Button { add(dayBefore) } label: {
                Text("The day before")
                if let when = presetTime(period) { Text(when) }
            }
        }
    }

    /// When a preset would fire: the due date (its time, or the start of an all-day due day) moved by the period.
    private func presetTime(_ period: Int) -> String? {
        guard let iso = task.dueDate, let due = DueDates.pickerDate(iso) else { return nil }
        return DueDates.fullLabel(due.addingTimeInterval(TimeInterval(period)), display: dateDisplay)
    }

    private func add(_ input: ReminderInput) {
        state.attempt { try services.store.addReminder(taskLocalId: task.localId, input) }
        askForPermission()
    }
}

extension ReminderRecord {
    /// The moment a relative reminder fires; nil for a fixed-time one, whose summary already says it.
    func firesAtText(display: DateDisplay) -> String? {
        guard relativePeriod != nil, relativeTo != nil, let reminderAt, let date = DueDates.parse(reminderAt) else { return nil }
        return DueDates.fullLabel(date, display: display)
    }

    func summary(display: DateDisplay) -> String {
        if let period = relativePeriod, let anchor = relativeTo {
            if let reminderAt, let fires = DueDates.parse(reminderAt),
               let dayBased = ReminderText.dayBased(period: period, anchor: anchor, fires: fires, display: display) {
                return dayBased
            }
            return ReminderText.relative(period: period, anchor: anchor)
        }
        guard let reminderAt, let date = DueDates.parse(reminderAt) else { return "Pending" }
        return DueDates.fullLabel(date, display: display)
    }
}
