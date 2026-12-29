import CriaKit
import SwiftUI

/// Settings > Dates and time: how dates are written, what "next week" and "weekend" mean when typed, when This Evening
/// starts and when a day-based reminder goes off. The timezone and week start are the account's own Vikunja settings.
/// No language row: iOS only switches an app's language when it ships translations, and this one is English only.
struct DatesTimeSections: View {
    let model: SettingsModel
    @Bindable var prefs: PreferencesModel
    /// False for a link-share session, which has no account settings to save.
    let serverEditable: Bool

    private var canSave: Bool { model.loaded && serverEditable }

    var body: some View {
        Section("Format") {
            SettingsLinkRow("Timezone", value: model.general.timezone.replacingOccurrences(of: "_", with: " ")) {
                TimezonePickerView(model: model)
            }
            .disabled(!canSave)
            Picker("Date", selection: $prefs.value.dateFormat) {
                Text("Automatic").tag(DateFormatPreference.automatic)
                Text("2026-12-31").tag(DateFormatPreference.iso)
                Text("12/31/2026").tag(DateFormatPreference.american)
                Text("31/12/2026").tag(DateFormatPreference.european)
            }
            Picker("Time", selection: $prefs.value.timeFormat) {
                Text("24-hour").tag(TimeFormatPreference.h24)
                Text("12-hour").tag(TimeFormatPreference.h12)
            }
            Picker("Week starts on", selection: weekStart) {
                ForEach(Weekdays.names.indices, id: \.self) { Text(Weekdays.names[$0]).tag($0) }
            }
            .disabled(!canSave)
        }
        Section {
            Picker("Next week", selection: $prefs.value.custom.nextWeekDay) {
                Text("Same day").tag(0)
                ForEach(Self.weekdays, id: \.number) { Text($0.name).tag($0.number) }
            }
            Picker("Weekend", selection: $prefs.value.custom.weekendDay) {
                Text("Saturday").tag(7)
                Text("Sunday").tag(1)
            }
            Picker("This Evening starts", selection: $prefs.value.custom.eveningHour) {
                Text("Off").tag(0)
                ForEach(eveningHours, id: \.self) { hour in Text(String(format: "%02d:00", hour)).tag(hour) }
            }
        } header: {
            Text("What words mean")
        } footer: {
            Text("Tasks due today from this time are grouped under This Evening.")
        }
        Section {
            DatePicker("Day reminders at", selection: dayReminderTime, displayedComponents: .hourAndMinute)
        } header: {
            Text("Reminders")
        } footer: {
            Text("When a \u{201C}day before\u{201D} reminder goes off.")
        }
    }

    // Bindings built outside the view builder (see `NewTasksSections`).
    private var weekStart: Binding<Int> {
        Binding(get: { model.general.weekStart }, set: { day in Task { await model.setWeekStart(day) } })
    }

    /// The day reminder time as a clock time for the picker; stored as minutes after midnight.
    private var dayReminderTime: Binding<Date> {
        Binding(
            get: {
                let minute = prefs.value.custom.dayReminderMinute
                return Calendar.cria.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let parts = Calendar.cria.dateComponents([.hour, .minute], from: date)
                prefs.value.custom.dayReminderMinute = (parts.hour ?? 9) * 60 + (parts.minute ?? 0)
            }
        )
    }

    /// The offered hours, plus the stored one when another client chose one outside them.
    private var eveningHours: [Int] {
        let stored = prefs.value.custom.eveningHour
        return Set(Array(16...22) + (stored > 0 ? [stored] : [])).sorted()
    }

    /// Monday first; numbers are `Calendar` weekdays (1 is Sunday).
    private static let weekdays: [(number: Int, name: String)] = [
        (2, "Monday"), (3, "Tuesday"), (4, "Wednesday"), (5, "Thursday"), (6, "Friday"), (7, "Saturday"), (1, "Sunday")
    ]
}

/// Timezone list grouped by region, searchable, with the current choice ticked.
struct TimezonePickerView: View {
    let model: SettingsModel
    @State private var groups: [TimezoneGroup] = []
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(filtered) { group in
                Section(group.label) {
                    ForEach(group.items) { item in
                        Button {
                            Task { await model.setTimezone(item.value) }
                            dismiss()
                        } label: {
                            HStack {
                                Text(item.label).foregroundStyle(Color(.foreground))
                                Spacer()
                                if item.value == model.general.timezone {
                                    Image(systemName: "checkmark").foregroundStyle(Color(.primary))
                                }
                            }
                        }
                    }
                }
            }
        }
        .criaSurface()
        .searchable(text: $query, prompt: "Search timezones")
        .navigationTitle("Timezone")
        .navigationBarTitleDisplayMode(.inline)
        .task { groups = SettingsOptions.groupTimezones(await model.timezones()) }
    }

    private var filtered: [TimezoneGroup] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return groups }
        return groups.compactMap { group in
            let items = group.items.filter {
                $0.value.localizedCaseInsensitiveContains(needle) || $0.label.localizedCaseInsensitiveContains(needle)
            }
            return items.isEmpty ? nil : TimezoneGroup(label: group.label, items: items)
        }
    }
}
