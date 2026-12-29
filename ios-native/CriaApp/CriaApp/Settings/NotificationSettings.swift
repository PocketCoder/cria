import CriaKit
import SwiftUI
import UserNotifications

/// Settings > Notifications: the master switch (asks the OS for permission), the badge, the morning summary and weekly
/// round-up (read by `SummaryScheduler`), the server's emails, and the in-app inbox.
struct NotificationSections: View {
    let services: AppServices
    let model: SettingsModel
    @Bindable var prefs: PreferencesModel
    /// Closes the Settings sheet (used when a notification opens a task).
    let onClose: () -> Void
    /// Nil until read, so the switch does not flick off and on as the screen opens.
    @State private var status: UNAuthorizationStatus?
    @Environment(\.scenePhase) private var scenePhase
    /// A share link has no user of its own: no activity inbox or email settings.
    @AppStorage(LinkShareSessionFlag.key) private var isLinkShare = false

    /// Off until the system allows them: turning it on is then what asks.
    private var notificationsOn: Bool { prefs.value.notificationsEnabled && status?.allowsDelivery != false }

    var body: some View {
        switchesSection
        summariesSection
        if !isLinkShare {
            emailSection
            Section {
                SettingsLinkRow("Activity") { NotificationsView(services: services, onClose: onClose) }
            }
        }
    }

    private var switchesSection: some View {
        Section {
            #if os(macOS)
            Toggle(isOn: notificationsBinding) {
                SettingRow("Task reminders", help: "With Complete and Snooze buttons.")
            }
            Toggle(isOn: badgeBinding) { SettingRow("Dock badge", help: "Open tasks overdue or due today.") }
            #else
            Toggle("Task reminders", isOn: notificationsBinding)
            Toggle(isOn: badgeBinding) { SettingRow("App icon badge", help: "Open tasks overdue or due today") }
            #endif
        } footer: {
            if status == .denied {
                VStack(alignment: .leading, spacing: 6) {
                    #if os(macOS)
                    Text("Notifications are turned off for Cria in System Settings.")
                    #else
                    Text("Notifications are turned off for Cria in iOS Settings.")
                    #endif
                    Button("Open Settings") { ExternalLink.openAppSettings() }
                }
            }
        }
        // Read again on coming back from the system's settings.
        .task(id: scenePhase) { await refreshStatus() }
    }

    private var summariesSection: some View {
        Section {
            Toggle("Morning summary", isOn: $prefs.value.morningSummaryEnabled)
            if prefs.value.morningSummaryEnabled {
                DatePicker("Arrives at", selection: morningTime, displayedComponents: .hourAndMinute)
            }
            Toggle("Weekly round-up", isOn: $prefs.value.weeklyRoundupEnabled)
            if prefs.value.weeklyRoundupEnabled {
                DatePicker("Arrives at", selection: weeklyTime, displayedComponents: .hourAndMinute)
            }
        } header: {
            Text("Summaries")
        } footer: {
            Text("The round-up arrives on \(Weekdays.name(model.general.weekStart)), the first day of your week.")
        }
        .disabled(!notificationsOn)
    }

    private var emailSection: some View {
        Section {
            Toggle("Reminders", isOn: emailReminders)
            Toggle("Overdue digest", isOn: overdueDigest)
            if model.general.overdueRemindersEnabled {
                DatePicker("Arrives at", selection: overdueTime, displayedComponents: .hourAndMinute)
            }
        } header: {
            Text("Email")
        } footer: {
            Text("Sent by your Vikunja server.")
        }
        .disabled(!model.loaded)
    }

    // Bindings built outside the view builder (see `NewTasksSections`), with closures rather than method references:
    // passing `setNotifications` itself made the compiler emit a thunk that crashed IRGen on x86_64.
    private var notificationsBinding: Binding<Bool> {
        Binding(get: { notificationsOn }, set: { enabled in setNotifications(enabled) })
    }

    private var badgeBinding: Binding<Bool> {
        Binding(get: { prefs.value.appIconBadge }, set: { enabled in setBadge(enabled) })
    }

    private var morningTime: Binding<Date> {
        Binding(
            get: { ClockTime.date(prefs.value.morningSummaryTime) },
            set: { date in prefs.value.morningSummaryTime = ClockTime.text(date) }
        )
    }

    private var weeklyTime: Binding<Date> {
        Binding(
            get: { ClockTime.date(prefs.value.weeklyRoundupTime) },
            set: { date in prefs.value.weeklyRoundupTime = ClockTime.text(date) }
        )
    }

    private var emailReminders: Binding<Bool> {
        Binding(
            get: { model.general.emailRemindersEnabled },
            set: { value in
                Task { await model.save(GeneralSettings.changeEmailReminders(value)) { $0.emailRemindersEnabled = value } }
            }
        )
    }

    private var overdueDigest: Binding<Bool> {
        Binding(
            get: { model.general.overdueRemindersEnabled },
            set: { value in
                Task { await model.save(GeneralSettings.changeOverdueReminders(value)) { $0.overdueRemindersEnabled = value } }
            }
        )
    }

    private var overdueTime: Binding<Date> {
        Binding(
            get: { ClockTime.date(model.general.overdueRemindersTime) },
            set: { date in
                let text = ClockTime.text(date)
                Task { await model.save(GeneralSettings.changeOverdueTime(text)) { $0.overdueRemindersTime = text } }
            }
        )
    }

    private func setNotifications(_ enabled: Bool) {
        guard enabled else {
            prefs.value.notificationsEnabled = false
            return
        }
        Task {
            let granted = await NotificationPermission.ask()
            await refreshStatus()
            prefs.value.notificationsEnabled = granted
        }
    }

    /// The badge needs the OS permission (it is part of the notification request), so turning it on asks if nobody has.
    private func setBadge(_ enabled: Bool) {
        prefs.value.appIconBadge = enabled
        guard enabled else { return }
        Task {
            await NotificationPermission.ask()
            await refreshStatus()
        }
    }

    private func refreshStatus() async {
        status = await NotificationPermission.status()
    }
}
