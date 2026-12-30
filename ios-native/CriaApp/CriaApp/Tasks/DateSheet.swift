import CriaKit
import SwiftUI

/// A task's repeat interval and mode, as the date sheet edits them alongside the due date.
struct RepeatValue: Equatable {
    var after: Int
    var mode: Int
}

/// The date sheet, in the Todoist style: type a date, tap a preset day or a calendar day, then set an optional time
/// and (for the due date) the repeat.
///
/// For one date, a preset or a typed date saves at once, a calendar day saves on the tick, and `onDone("")` clears it.
/// For a task's due and start dates together, two rows at the top choose which one the sheet sets, a line says where the
/// task will appear, and only the tick saves.
struct DateSheet: View {
    private let title: String
    private let hasStart: Bool
    /// Nil hides the Repeat row: start and end dates do not repeat.
    private let repeatValue: RepeatValue?
    private let onSave: (_ due: String, _ start: String, _ repeatValue: RepeatValue?) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dateDisplay) private var dateDisplay
    @State private var typed = ""
    /// A single date is kept as the due one.
    @State private var draft: TaskDatesDraft
    @State private var field: TaskDatesDraft.Field
    @State private var editingTime = false
    @State private var repeatChoice: RepeatValue?

    /// One date.
    init(
        title: String, iso: String?, repeatValue: RepeatValue? = nil,
        onDone: @escaping (_ iso: String, _ repeatValue: RepeatValue?) -> Void
    ) {
        self.title = title
        self.repeatValue = repeatValue
        hasStart = false
        onSave = { due, _, chosen in onDone(due, chosen) }
        _draft = State(initialValue: TaskDatesDraft(due: iso))
        _field = State(initialValue: .due)
        _repeatChoice = State(initialValue: repeatValue)
    }

    /// A task's due and start dates, opened at `editing`. An empty string clears a date.
    init(
        due: String?, start: String?, editing: TaskDatesDraft.Field, repeatValue: RepeatValue? = nil,
        onSave: @escaping (_ due: String, _ start: String, _ repeatValue: RepeatValue?) -> Void
    ) {
        title = "Dates"
        self.repeatValue = repeatValue
        hasStart = true
        self.onSave = onSave
        _draft = State(initialValue: TaskDatesDraft(due: due, start: start))
        _field = State(initialValue: editing)
        _repeatChoice = State(initialValue: repeatValue)
    }

    private var day: Date? { draft[field].day }
    private var time: Date? { draft[field].time }

    var body: some View { sheetContent.macSheetFrame(width: 420, height: 640) }

    @ViewBuilder private var sheetContent: some View {
        NavigationStack {
            List {
                if hasStart { fieldSection }
                typeSection
                Section {
                    ForEach(QuickAddDatePreset.allCases, id: \.self) { presetRow($0) }
                    if day != nil {
                        Button(role: .destructive, action: clear) {
                            HStack {
                                Label(clearTitle, systemImage: "calendar.badge.minus")
                                Spacer()
                            }
                        }
                    }
                }
                .macRowSeparatorHidden()
                Section {
                    dayPicker
                }
                Section {
                    timeRows
                    if field == .due, repeatChoice != nil { repeatRow }
                }
            }
            .criaSurface()
            .contentMargins(.top, 8, for: .scrollContent)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: finish)
                        .disabled(day == nil && !hasStart)
                }
            }
        }
        .presentationDetents([.large])
    }

    // MARK: Due and start

    private var fieldSection: some View {
        Section {
            fieldRow(.due, title: "Due", detail: "The day it appears on", symbol: TaskSymbol.due)
            fieldRow(.start, title: "Starts", detail: "Optional, for longer jobs", symbol: TaskSymbol.start)
        } footer: {
            let due = draft.due.iso()
            Text(TaskDateText.placement(due: due.isEmpty ? nil : due, now: Date(), display: dateDisplay))
        }
    }

    private func fieldRow(_ which: TaskDatesDraft.Field, title: String, detail: String, symbol: String) -> some View {
        let iso = draft[which].iso()
        let value = iso.isEmpty ? nil : TaskDateText.value(iso, now: Date(), display: dateDisplay)
        return Button { choose(which) } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).foregroundStyle(Color(.primary)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).fontWeight(.semibold).foregroundStyle(Color(.foreground))
                    Text(detail).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                }
                Spacer(minLength: 8)
                Text(value ?? "Add").foregroundStyle(value == nil ? Color(.primary) : Color(.foreground))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
        .listRowBackground(which == field ? Color(.primarySoft) : Color(.cell))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title). \(detail)")
        .accessibilityValue(value ?? "None")
        .accessibilityAddTraits(which == field ? [.isButton, .isSelected] : .isButton)
    }

    private func choose(_ which: TaskDatesDraft.Field) {
        guard which != field else { return }
        withMotion(.snappy) {
            field = which
            editingTime = false
            typed = ""
        }
    }

    /// The last moment a start can have: the end of the due day.
    private var latestDay: Date? {
        guard field == .start, let due = draft.due.day else { return nil }
        return Calendar.cria.dateInterval(of: .day, for: due)?.end.addingTimeInterval(-1)
    }

    // MARK: Day

    /// The system's graphical calendar on iOS; on the Mac, where that one is a clipped mini calendar, the Cria grid.
    @ViewBuilder private var dayPicker: some View {
        #if os(macOS)
        CriaCalendar(selection: daySelection, hasSelection: day != nil, latest: latestDay)
            .id(field)
            .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
        #else
        Group {
            if day == nil {
                // The graphical DatePicker always draws a chosen day; the multiple-date one can draw none, so today
                // only looks like today until a tap chooses a day.
                if let latestDay {
                    MultiDatePicker("Day", selection: firstPick, in: ..<latestDay)
                } else {
                    MultiDatePicker("Day", selection: firstPick)
                }
            } else if let latestDay {
                DatePicker("Day", selection: daySelection, in: ...latestDay, displayedComponents: .date)
            } else {
                DatePicker("Day", selection: daySelection, displayedComponents: .date)
            }
        }
        .datePickerStyle(.graphical)
        .labelsHidden()
        // A calendar of its own for each date, so it opens at that date's month.
        .id(field)
        #endif
    }

    #if os(iOS)
    /// The first day tapped, while none is set.
    private var firstPick: Binding<Set<DateComponents>> {
        Binding(get: { [] }, set: { days in
            guard let date = days.first.flatMap({ Calendar.cria.date(from: $0) }) else { return }
            draft.setDay(date, for: field)
        })
    }
    #endif

    private var daySelection: Binding<Date> {
        Binding(get: { day ?? unsetDay }, set: { draft.setDay($0, for: field) })
    }

    /// Where the calendar opens with no day set: today, or the due day when a start has to be earlier than that.
    private var unsetDay: Date {
        let today = Calendar.cria.startOfDay(for: Date())
        return latestDay.map { min($0, today) } ?? today
    }

    @ViewBuilder private var typeSection: some View {
        Section {
            TextField("Type a date", text: $typed)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .onSubmit(applyTyped)
            if let typedISO {
                Button(action: applyTyped) {
                    Label(DueDates.label(typedISO, now: Date(), display: dateDisplay), systemImage: "return")
                }
                .disabled(!canApplyTyped)
                if !canApplyTyped {
                    Text("A start can't be after the due date").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                }
            } else if !typed.trimmingCharacters(in: .whitespaces).isEmpty {
                Text("Try “fri 5pm”, “next week” or “30 May”")
                    .font(Theme.caption)
                    .foregroundStyle(Color(.mutedForeground))
            }
        }
    }

    private func presetRow(_ preset: QuickAddDatePreset) -> some View {
        let presetDay = DueDates.calendarDate(preset.iso(now: Date())) ?? Date()
        return Button {
            draft.setDay(presetDay, for: field)
            // As Vikunja-web's shortcuts do: the account's default due time, unless a time is already chosen here.
            // Not for today once that time has gone by, which would make the task overdue at once.
            if field == .due, time == nil, let defaultTime = QuickAddDefaults.current().dueTime, !defaultTime.hasPassed(on: presetDay) {
                draft[field].time = defaultTime.date(on: presetDay)
            }
            if !hasStart { finish() }
        } label: {
            HStack {
                Label { Text(preset.title).foregroundStyle(Color(.foreground)) } icon: {
                    Image(systemName: preset.symbol).foregroundStyle(preset.tint)
                }
                Spacer()
                Text(presetDay.formatted(.dateTime.weekday(.abbreviated)))
                    .foregroundStyle(Color(.mutedForeground))
            }
        }
        .disabled(!draft.allows(presetDay, for: field))
    }

    @ViewBuilder private var timeRows: some View {
        Button {
            withMotion(.snappy) {
                editingTime.toggle()
                if editingTime && time == nil { draft[field].time = Self.nine }
            }
        } label: {
            HStack {
                Label("Time", systemImage: "clock").foregroundStyle(Color(.foreground))
                Spacer()
                Text(time.map { DueDates.timeLabel($0, display: dateDisplay) } ?? "None")
                    .foregroundStyle(Color(.mutedForeground))
                Image(systemName: "chevron.right")
                    .font(Theme.caption)
                    .foregroundStyle(Color(.mutedForeground))
                    .rotationEffect(.degrees(editingTime ? 90 : 0))
            }
        }
        if editingTime {
            DatePicker("Time", selection: Binding(get: { time ?? Self.nine }, set: { draft[field].time = $0 }),
                       displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
            Button("Remove time", role: .destructive) {
                withMotion(.snappy) {
                    draft[field].time = nil
                    editingTime = false
                }
            }
        }
    }

    private var repeatRow: some View {
        let current = repeatChoice.map { RepeatChoice(repeatAfter: $0.after, repeatMode: $0.mode) } ?? .never
        return Picker(selection: Binding<RepeatChoice>(get: { current }, set: { choice in
            guard RepeatChoice.presets.contains(choice) else { return }
            repeatChoice = RepeatValue(after: choice.repeatAfter, mode: choice.repeatMode)
        })) {
            ForEach(RepeatChoice.presets) { Text($0.title).tag($0) }
            if current == .custom, let value = repeatChoice {
                Text(RepeatLabel.label(repeatAfter: value.after, repeatMode: value.mode)).tag(RepeatChoice.custom)
            }
        } label: {
            Label("Repeat", systemImage: "repeat")
        }
    }
}

// MARK: Typing, clearing and saving

extension DateSheet {
    private var canApplyTyped: Bool {
        typedISO.flatMap { DueDates.pickerDate($0) }.map { draft.allows($0, for: field) } ?? false
    }

    private var typedISO: String? {
        let text = typed.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : parseDatePhrase(text)
    }

    /// Where a newly added time starts: the account's default due time (as Vikunja-web's date picker does), else 09:00.
    private static var nine: Date {
        if let time = QuickAddDefaults.current().dueTime { return time.date() }
        return Calendar.cria.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date()
    }

    /// A typed phrase sets the day, and the time when it names one ("fri 5pm"); a phrase with no time keeps the time
    /// already chosen.
    private func applyTyped() {
        guard let parsed = typedISO, let date = DueDates.pickerDate(parsed), draft.allows(date, for: field) else { return }
        draft.setDay(date, for: field)
        if DueDates.hasTimeOfDay(parsed) { draft[field].time = date }
        typed = ""
        if !hasStart { finish() }
    }

    private var clearTitle: String {
        guard hasStart else { return "No date" }
        return field == .due ? "No due date" : "No start date"
    }

    private func clear() {
        draft.clear(field)
        editingTime = false
        if !hasStart { finish() }
    }

    private func finish() {
        onSave(draft.due.iso(), draft.start.iso(), repeatChoice)
        dismiss()
    }
}

extension DateSheet {
    /// A task's Dates sheet. The patch holds only what changed; nothing changed, nothing is saved.
    init(task: TaskRecord, editing: TaskDatesDraft.Field, onSave: @escaping (TaskPatch) -> Void) {
        let current = RepeatValue(after: task.repeatAfter, mode: task.repeatMode)
        let before = TaskDatesDraft(due: task.dueDate, start: task.startDate)
        self.init(due: task.dueDate, start: task.startDate, editing: editing, repeatValue: current) { due, start, chosen in
            var patch = TaskPatch()
            var changed = false
            if due != before.due.iso() {
                patch.dueDate = due
                changed = true
            }
            if start != before.start.iso() {
                patch.startDate = start
                changed = true
            }
            if let chosen, chosen != current {
                patch.repeatAfter = chosen.after
                patch.repeatMode = chosen.mode
                changed = true
            }
            if changed { onSave(patch) }
        }
    }
}

extension QuickAddDatePreset {
    /// Today's value for the preset, with the account's default due time when it has one.
    var isoWithDefaultTime: String { iso(now: Date(), defaultDueTime: QuickAddDefaults.current().dueTime) }

    var symbol: String {
        switch self {
        case .today: return "calendar"
        case .tomorrow: return "sun.max"
        case .thisWeekend: return "sofa"
        case .nextWeek: return "arrow.forward.square"
        }
    }

    var tint: Color {
        switch self {
        case .today: return Color(.success)
        case .tomorrow: return Color(.marigold700)
        case .thisWeekend: return Color(.info)
        case .nextWeek: return Color(.primary)
        }
    }
}
