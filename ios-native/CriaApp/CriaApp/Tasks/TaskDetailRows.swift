import CriaKit
import SwiftUI

/// A date row: its icon (a calendar for the due date), then the date and time as separate pills (a compact picker draws
/// each). "Add" until a date is set; the trailing menu then removes the time or the whole date (`onChange("")` clears it).
struct DateFieldRow: View {
    let title: String
    var systemImage = TaskSymbol.due
    let iso: String?
    let onChange: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At accessibility sizes the pills drop under the title instead of squeezing beside it.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            Label(title, systemImage: systemImage)
            if !stacked { Spacer(minLength: 8) }
            HStack(spacing: 8) { controls }
        }
        .padding(.vertical, stacked ? 8 : 0)
        .frame(minHeight: 56)
    }

    @ViewBuilder private var controls: some View {
        if let iso, let current = DueDates.pickerDate(iso) {
            let timed = DueDates.hasTimeOfDay(iso)
            DatePicker("\(title) date", selection: Binding(get: { current }, set: { write($0, timed: timed) }),
                       displayedComponents: [.date])
                .labelsHidden()
            if timed {
                DatePicker("\(title) time", selection: Binding(get: { current }, set: { write($0, timed: true) }),
                           displayedComponents: [.hourAndMinute])
                    .labelsHidden()
            } else {
                Button("Add time") { setTimed(current: current) }
                    .accessibilityLabel("Add \(title.lowercased()) time")
                    .font(Theme.chip)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
            }
            removeMenu(current: current, timed: timed)
        } else {
            Button("Add") { onChange(DueDates.allDayISO(for: Date())) }
                .accessibilityLabel("Add \(title.lowercased()) date")
                .font(Theme.chip)
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
                .tint(Color(.primary))
        }
    }

    private func removeMenu(current: Date, timed: Bool) -> some View {
        Menu {
            if timed {
                Button("Remove time", systemImage: "clock.badge.xmark") { write(current, timed: false) }
            }
            Button("Remove date", systemImage: "calendar.badge.minus", role: .destructive) { onChange("") }
        } label: {
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(Color(.mutedForeground))
                .accessibilityHidden(true)
                .frame(minWidth: 28, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
        .accessibilityLabel("Remove \(title.lowercased()) date")
    }

    private func write(_ date: Date, timed: Bool) {
        onChange(timed ? DueDates.timedISO(date) : DueDates.allDayISO(for: date))
    }

    private func setTimed(current: Date) {
        let nine = Calendar.cria.date(bySettingHour: 9, minute: 0, second: 0, of: current) ?? current
        write(nine, timed: true)
    }
}

/// The start and end dates together, from the ••• menu. Each change is saved at once.
struct SpanSheet: View {
    let task: TaskRecord
    let apply: (TaskPatch) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                DateFieldRow(title: "Start", systemImage: TaskSymbol.start, iso: task.startDate) { save(\.startDate, $0) }
                DateFieldRow(title: "End", systemImage: "calendar", iso: task.endDate) { save(\.endDate, $0) }
            }
            .criaSurface()
            .navigationTitle("Start and end dates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium])
        .macSheetFrame(width: 420, height: 240)
    }

    private func save(_ field: WritableKeyPath<TaskPatch, String?>, _ iso: String) {
        var patch = TaskPatch()
        patch[keyPath: field] = iso
        apply(patch)
    }
}

struct FlowLabels: View {
    let labels: [LabelRecord]

    var body: some View {
        if labels.isEmpty {
            Text("No labels").foregroundStyle(Color(.mutedForeground))
        } else {
            // A row while it fits, else one label per line (many labels, or accessibility text sizes).
            ViewThatFits(in: .horizontal) {
                HStack { chips }
                VStack(alignment: .leading, spacing: 6) { chips }
            }
        }
    }

    private var chips: some View {
        ForEach(labels, id: \.localId) { label in
            CriaChip(text: label.title, systemImage: "tag", tint: Color(hexString: label.hexColor) ?? Color(.info))
        }
    }
}

/// Toggle existing labels on the task, or create one by typing its name: quick add's picker, saving each change.
struct LabelPickerSheet: View {
    let services: AppServices
    let taskLocalId: String
    let selected: [LabelRecord]
    let all: [LabelRecord]
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    @State private var failure: String?

    var body: some View {
        QuickAddLabelPicker(services: services, selected: titles, all: all)
            .presentationDetents([.medium, .large])
            .errorHaptic(failure)
            .failureAlert(message: $failure)
    }

    // ponytail: the picker goes by title, so two labels with the same name act as one.
    private var titles: Binding<[String]> {
        Binding(get: { selected.map(\.title) }, set: { save($0) })
    }

    private func save(_ titles: [String]) {
        func same(_ first: String, _ second: String) -> Bool { first.caseInsensitiveCompare(second) == .orderedSame }
        do {
            for label in selected where !titles.contains(where: { same($0, label.title) }) {
                try undo.toggleLabel(services, taskLocalId: taskLocalId, labelLocalId: label.localId)
            }
            for title in titles where !selected.contains(where: { same($0.title, title) }) {
                if let label = all.first(where: { same($0.title, title) }) {
                    try undo.toggleLabel(services, taskLocalId: taskLocalId, labelLocalId: label.localId)
                } else {
                    try services.store.applyLabels(byTitle: [title], toTask: taskLocalId)
                }
            }
        } catch {
            failure = ErrorMessage.text(for: error)
        }
    }
}
