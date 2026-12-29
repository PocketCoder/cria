import CriaKit
#if os(macOS)
import KeyboardShortcuts
#endif
import SwiftUI

/// Settings > New tasks: what a new task starts with, how a typed line is read (`QuickAddSheet`), and what Ramble and
/// the photo import do. The defaults and the shortcut style are the account's own Vikunja settings; the rest is Cria's.
struct NewTasksSections: View {
    let model: SettingsModel
    @Bindable var prefs: PreferencesModel
    let projects: [ProjectRecord]
    /// False for a link-share session, which has no account settings to save.
    let serverEditable: Bool

    private var canSave: Bool { model.loaded && serverEditable }
    private var shortcutsOff: Bool { model.general.quickAddMagicMode == QuickAddMagicMode.disabled.rawValue }

    var body: some View {
        NewTaskDefaultsSections(model: model, projects: projects).disabled(!canSave)
        typingSection
        captureSection
    }

    private var typingSection: some View {
        Section {
            #if os(macOS)
            LabeledContent {
                KeyboardShortcuts.Recorder(for: .quickAdd)
            } label: {
                SettingRow("Global shortcut", help: "Opens New Task from any app.")
            }
            #endif
            Toggle("Detect dates", isOn: $prefs.value.custom.detectDates)
            Picker("Shortcuts", selection: shortcutStyle) {
                ForEach(Self.styles, id: \.tag) { Text($0.title).tag($0.tag) }
            }
            .disabled(!canSave)
            Toggle(isOn: $prefs.value.custom.expandedQuickAdd) {
                SettingRow("Extra shortcuts", help: Self.extraHelp)
            }
            .disabled(shortcutsOff)
            SettingsLinkRow("Quick add buttons", value: "\(prefs.value.custom.quickAddActions.count)") {
                QuickAddSettingsView(prefs: prefs)
            }
        } header: {
            Text("Typing a task")
        } footer: {
            #if os(iOS)
            Text(typingFooter)
            #endif
        }
    }

    private var captureSection: some View {
        Section("Ramble and photos") {
            // Read by RambleSheet when it builds the prompt. Tags need the shortcuts, so it is off with them.
            if AIStatus.shared.isOfferable {
                Toggle("Ramble picks projects and labels", isOn: $prefs.value.rambleChoosesTags)
                    .disabled(shortcutsOff)
            }
            Picker("Photo project", selection: photoProject) {
                Text("Ask each time").tag("")
                ForEach(projects, id: \.localId) { Text($0.title).tag($0.localId) }
            }
            LabeledContent("Photo label") {
                TextField("Photo label", text: $prefs.value.photoLabel, prompt: Text("None"))
                    .multilineTextAlignment(.trailing)
                    #if os(macOS)
                    // The Mac form would otherwise show the field's title as a second label beside the row's.
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 180)
                    #endif
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
        .task { await AIStatus.shared.refresh() }
    }

    #if os(macOS)
    // The Mac's menu has room for the symbols, and its Extra shortcuts row carries the rest of the iPhone's footer.
    private static let styles: [(tag: String, title: String)] = [
        ("vikunja", "Vikunja (*label +project !priority)"), ("todoist", "Todoist (@label #project !priority)"), ("disabled", "Off")
    ]
    private static let extraHelp: String? = "p1 to p4, every! day, {deadline}, 9\u{2011}10am, and for 1h."
    #else
    private static let styles: [(tag: String, title: String)] = [
        ("vikunja", "Vikunja"), ("todoist", "Todoist"), ("disabled", "Off")
    ]
    private static let extraHelp: String? = nil

    private var typingFooter: String {
        let extra = "Extra shortcuts add p1 to p4, every! day, {deadline}, 9\u{2011}10am, and for 1h."
        switch model.general.quickAddMagicMode {
        case "disabled": return "Labels, projects, and priorities stay in the title as you typed them."
        case "todoist": return "Todoist style: @label #project !priority. " + extra
        default: return "Vikunja style: *label +project !priority. " + extra
        }
    }
    #endif

    // Bindings built outside the view builder: a `Binding(get:set:)` inline in a Mac settings body has crashed the
    // compiler (IRGen) before.
    private var shortcutStyle: Binding<String> {
        Binding(get: { model.general.quickAddMagicMode }, set: { mode in Task { await model.setQuickAddMode(mode) } })
    }

    private var photoProject: Binding<String> {
        Binding(get: { prefs.value.photoProjectId ?? "" }, set: { id in prefs.value.photoProjectId = id.isEmpty ? nil : id })
    }
}

/// The project a new task goes to, and the two defaults Vikunja-web keeps in the account's `frontend_settings`: the time
/// a deadline typed without one gets, and the reminders given to a task with a deadline. See `QuickAddDefaults`.
private struct NewTaskDefaultsSections: View {
    let model: SettingsModel
    let projects: [ProjectRecord]
    @Environment(\.dateDisplay) private var dateDisplay
    /// The time shown while a change waits to be saved: the Mac stepper changes it a minute per click, so a save
    /// goes out only once the clicks stop.
    @State private var draftTime: Date?
    @State private var pendingSave: Task<Void, Never>?

    private var defaults: QuickAddDefaults { model.general.quickAddDefaults }

    var body: some View {
        Section {
            Picker("Project", selection: project) {
                Text("Inbox").tag(0)
                ForEach(projects.filter { ($0.serverId ?? 0) > 0 }, id: \.localId) { Text($0.title).tag($0.serverId ?? 0) }
            }
            Toggle("Deadline time", isOn: dueTimeOn)
            if defaults.dueTime != nil {
                DatePicker("Time", selection: dueTime, displayedComponents: .hourAndMinute)
            }
        } header: {
            Text("Defaults")
        } footer: {
            Text(timeFooter)
        }
        Section {
            #if os(macOS)
            LabeledContent("Reminders") {
                Menu(DefaultReminders.summary(model)) { DefaultReminderToggles(model: model) }
                    .buttonStyle(.bordered)
                    .fixedSize()
            }
            #else
            SettingsLinkRow("Reminders", value: DefaultReminders.summary(model)) { DefaultRemindersView(model: model) }
            #endif
        } footer: {
            Text("Given to every new task with a deadline. Any that would already have passed are left out.")
        }
    }

    private var timeFooter: String {
        guard let time = defaults.dueTime else { return "Dates typed without a time have none." }
        let label = DueDates.timeLabel(time.date(), display: dateDisplay)
        return "Dates typed without a time get this one. Adding something for today after \(label)? "
            + "It stays due today with no time, so it never starts out overdue."
    }

    private var project: Binding<Int> {
        Binding(get: { model.general.defaultProjectId }, set: { id in Task { await model.setDefaultProject(id) } })
    }

    private var dueTimeOn: Binding<Bool> {
        Binding(
            get: { defaults.dueTime != nil },
            set: { enabled in
                pendingSave?.cancel()
                draftTime = nil
                let time = enabled ? (defaults.dueTime ?? DefaultDueTime(hour: 9, minute: 0)) : nil
                Task { await model.setDefaultDueTime(time) }
            }
        )
    }

    private var dueTime: Binding<Date> {
        Binding(
            get: { draftTime ?? defaults.dueTime?.date() ?? Date() },
            set: { date in
                let parts = Calendar.cria.dateComponents([.hour, .minute], from: date)
                guard let time = DefaultDueTime(hour: parts.hour ?? 9, minute: parts.minute ?? 0) else { return }
                draftTime = date
                pendingSave?.cancel()
                pendingSave = Task {
                    try? await Task.sleep(for: .milliseconds(800))
                    guard !Task.isCancelled else { return }
                    await model.setDefaultDueTime(time)
                    draftTime = nil
                }
            }
        )
    }
}

@MainActor
private enum DefaultReminders {
    static func summary(_ model: SettingsModel) -> String {
        let held = model.general.quickAddDefaults.reminderPeriods
        let periods = QuickAddDefaults.options(including: held).filter { held.contains($0) }
        return periods.isEmpty ? "None" : periods.map { QuickAddDefaults.title(forPeriod: $0) }.joined(separator: ", ")
    }

    static func binding(_ period: Int, _ model: SettingsModel) -> Binding<Bool> {
        Binding(
            get: { model.general.quickAddDefaults.reminderPeriods.contains(period) },
            set: { enabled in
                var held = Set(model.general.quickAddDefaults.reminderPeriods)
                if enabled { held.insert(period) } else { held.remove(period) }
                let next = QuickAddDefaults.options(including: Array(held)).filter { held.contains($0) }
                Task { await model.setDefaultReminders(next) }
            }
        )
    }
}

private struct DefaultReminderToggles: View {
    let model: SettingsModel

    var body: some View {
        ForEach(QuickAddDefaults.options(including: model.general.quickAddDefaults.reminderPeriods), id: \.self) { period in
            Toggle(QuickAddDefaults.title(forPeriod: period), isOn: DefaultReminders.binding(period, model))
        }
    }
}

#if os(iOS)
/// Settings > New tasks > Reminders: any number of them.
private struct DefaultRemindersView: View {
    let model: SettingsModel

    var body: some View {
        SettingsScreen("Reminders", model: model) {
            Section {
                DefaultReminderToggles(model: model)
            } footer: {
                Text("Given to every new task with a deadline. Any that would already have passed are left out.")
            }
            .disabled(!model.loaded)
        }
    }
}
#endif
