import CriaKit
import SwiftUI

/// The open card's reminder button: the presets that count from the deadline, an hour from now, or tomorrow at 09:00.
/// The bell fills while the task has a reminder; listing, editing and custom times are in All details.
struct InlineReminderMenu: View {
    let services: AppServices
    let task: TaskRecord
    let size: CGFloat
    let onFailure: (String) -> Void
    @State private var reminders: LiveValue<[ReminderRecord]>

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
                Section("From the deadline") {
                    ForEach(reminderPresets, id: \.period) { preset in
                        Button(preset.title) { add(ReminderInput(period: preset.period, relativeTo: .dueDate)) }
                    }
                }
            }
            Button("In one hour") { add(ReminderInput(triggerAt: DueDates.timedISO(Date().addingTimeInterval(3600)))) }
            Button("Tomorrow at 09:00") { add(ReminderInput(triggerAt: DueDates.timedISO(Self.tomorrowMorning))) }
        } label: {
            Image(systemName: reminders.value.isEmpty ? "bell" : "bell.fill")
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .accessibilityLabel("Reminder")
        .accessibilityValue(reminders.value.isEmpty ? "None" : "\(reminders.value.count)")
        .task { await reminders.run() }
    }

    private static var tomorrowMorning: Date {
        let calendar = Calendar.cria
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: Date())) ?? Date()
        return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }

    private func add(_ input: ReminderInput) {
        do {
            try services.store.addReminder(taskLocalId: task.localId, input)
        } catch {
            onFailure(ErrorMessage.text(for: error))
        }
    }
}
