import CriaKit
import SwiftUI

/// The open card's reminder button: the presets that count from the due date, an hour from now, tomorrow at 09:00, or
/// a custom date and time. The bell fills while the task has a reminder; listing and editing them are in All details.
struct InlineReminderMenu: View {
    let services: AppServices
    let task: TaskRecord
    let size: CGFloat
    let onFailure: (String) -> Void
    @State private var reminders: LiveValue<[ReminderRecord]>
    @State private var choosingTime = false

    init(services: AppServices, task: TaskRecord, size: CGFloat, onFailure: @escaping (String) -> Void) {
        self.services = services
        self.task = task
        self.size = size
        self.onFailure = onFailure
        let store = services.store, id = task.localId
        _reminders = State(initialValue: LiveValue(initial: []) {
            observeStore(store, kinds: [.tasks]) { reading in try reading.reminders(forTask: id) }
        })
    }

    var body: some View {
        Menu {
            if task.dueDate != nil {
                Section("Remind me before it's due") {
                    ForEach(reminderPresets, id: \.period) { preset in
                        Button(preset.title) { add(ReminderInput(period: preset.period, relativeTo: .dueDate)) }
                    }
                    if let dayBefore = QuickAddReminder.daysBeforeDue(days: 1, minute: nil).input(dueDate: task.dueDate) {
                        Button("The day before") { add(dayBefore) }
                    }
                }
            }
            Section("Remind me at a set time") {
                Button("In one hour") { add(ReminderInput(triggerAt: DueDates.timedISO(Date().addingTimeInterval(3600)))) }
                Button("Tomorrow at 09:00") { add(ReminderInput(triggerAt: DueDates.timedISO(Self.tomorrowMorning))) }
                Button("Pick a date and time…") { choosingTime = true }
            }
        } label: {
            Image(systemName: reminders.value.isEmpty ? "bell" : "bell.fill")
                .frame(width: size, height: size)
                .touchExpanded(horizontal: 2, vertical: 4)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .popover(isPresented: $choosingTime) {
            DateSheet(title: "Remind me", iso: nil) { iso, _ in
                guard !iso.isEmpty else { return }
                add(ReminderInput(triggerAt: Self.timed(iso)))
            }
        }
        .accessibilityLabel("Reminder")
        .accessibilityValue(reminders.value.isEmpty ? "None" : "\(reminders.value.count)")
        .task { await reminders.run() }
    }

    private static var tomorrowMorning: Date {
        let calendar = Calendar.cria
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) ?? Date()
        return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }

    /// A day picked without a time goes off at the day-reminder time (Settings > Dates and time).
    private static func timed(_ iso: String) -> String {
        let minute = CriaRules.current.dayReminderMinute
        return DefaultDueTime(hour: minute / 60, minute: minute % 60)?.applying(to: iso) ?? iso
    }

    private func add(_ input: ReminderInput) {
        do {
            try services.store.addReminder(taskLocalId: task.localId, input)
            Task { await NotificationPermission.askForReminder() }
        } catch {
            onFailure(ErrorMessage.text(for: error))
        }
    }
}
