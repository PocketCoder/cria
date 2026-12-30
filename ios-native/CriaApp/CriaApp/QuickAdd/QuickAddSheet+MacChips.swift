import CriaKit
import SwiftUI

#if os(macOS)
/// The Mac panel's chips row: Project, Due, Starts (once set), Priority, Labels and Reminder, 30pt high. Each opens a menu,
/// and a chip is grey until it has a value, then turns the accent: one colour for "set", not one per chip.
extension QuickAddSheet {
    var panelChips: some View {
        HStack(spacing: 6) {
            panelProjectMenu
            panelDateMenu
            if TaskDateText.showsStart(model.startISO, due: model.dueISO) { panelStartMenu }
            panelPriorityMenu
            panelLabelsMenu
            QuickAddReminderMenu(
                reminders: $model.reminders, hasDueDate: !model.dueISO.isEmpty, onCustom: { pickerSheet = .reminder },
                unsetTint: Self.unsetTint, emptyTitle: "Reminder", setTint: Color(.primary)
            )
            .frame(height: 30)
            parsedChips
        }
        // The large chip (SF 13, 12pt sides): the regular one read too small in the panel.
        .environment(\.criaChipSize, .large)
    }

    private static var unsetTint: Color { MacTheme.label2 }

    private var panelProjectMenu: some View {
        Menu {
            Picker("Project", selection: $model.pickedProjectId) {
                ForEach(model.projects, id: \.localId) { Text($0.title).tag($0.localId) }
            }
            .pickerStyle(.inline)
        } label: {
            let chip = model.projectChip
            let set = model.picked.contains(.project) || model.typedProjectTitle != nil
            CriaChip(text: chip.title ?? "Project", systemImage: "tray", tint: set ? Color(.primary) : Self.unsetTint)
        }
        .macChipMenu()
        .frame(height: 30)
        .accessibilityLabel("Project")
    }

    private var panelStartMenu: some View {
        Menu {
            Button("Choose Start Date…") { pickerSheet = .start }
            Button("No Start Date", role: .destructive) { model.startISO = "" }
        } label: {
            CriaChip.start(TaskDateText.start(model.startISO, now: Date(), display: dateDisplay))
        }
        .macChipMenu()
        .frame(height: 30)
        .accessibilityLabel("Start date")
    }

    private var panelDateMenu: some View {
        Menu {
            Button("Today") { model.setDue(presetISO(for: Date())) }
            Button("Tomorrow") { model.setDue(presetISO(for: dayFromToday(1))) }
            Button("Next Week") { model.setDue(presetISO(for: dayFromToday(7))) }
            Divider()
            Button("Choose Dates…") { pickerSheet = .date }
            if model.startISO.isEmpty { Button("Add Start Date…") { pickerSheet = .start } }
            if !model.dueISO.isEmpty {
                Button("No Due Date", role: .destructive) { model.setDue("") }
            }
        } label: {
            if model.dueISO.isEmpty {
                CriaChip(text: "Due date", systemImage: TaskSymbol.due, tint: Self.unsetTint)
            } else {
                CriaChip.due(TaskDateText.due(model.dueISO, now: Date(), display: dateDisplay), iso: model.dueISO)
            }
        }
        .macChipMenu()
        .frame(height: 30)
        .accessibilityLabel("Due date")
    }

    /// The day as a due date, with the account's default due time when it has one (as Vikunja-web's shortcuts do).
    private func presetISO(for day: Date) -> String {
        let iso = DueDates.allDayISO(for: day)
        return QuickAddDefaults.current().dueTime?.applyingToDeadline(iso) ?? iso
    }

    private func dayFromToday(_ days: Int) -> Date {
        Calendar.cria.date(byAdding: .day, value: days, to: Date()) ?? Date()
    }

    private var panelPriorityMenu: some View {
        Menu {
            Picker("Priority", selection: $model.pickedPriority) {
                ForEach(0...5, id: \.self) { Text($0 == 0 ? "No priority" : "Priority \($0)").tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            CriaChip(
                text: model.priority == 0 ? "Priority" : "P\(model.priority)", systemImage: TaskSymbol.priority,
                tint: model.priority == 0 ? Self.unsetTint : Color(.primary)
            )
        }
        .macChipMenu()
        .frame(height: 30)
        .accessibilityLabel("Priority")
    }

    private var panelLabelsMenu: some View {
        Menu {
            ForEach(model.allLabels.map(\.title), id: \.self) { title in
                Toggle(title, isOn: labelBinding(title))
            }
            if !model.allLabels.isEmpty { Divider() }
            Button("More Labels…") { pickerSheet = .labels }
        } label: {
            CriaChip(
                text: model.labelTitles.isEmpty ? "Labels" : model.labelTitles.joined(separator: ", "), systemImage: "tag",
                tint: labelsChipTint
            )
        }
        .macChipMenu()
        .frame(height: 30)
        .accessibilityLabel("Labels")
    }

    /// One label shows in its own colour; several share the chip, so it takes the accent.
    private var labelsChipTint: Color {
        guard let first = model.labelTitles.first else { return Self.unsetTint }
        return model.labelTitles.count == 1 ? labelTint(first) : Color(.primary)
    }

    private func labelBinding(_ title: String) -> Binding<Bool> {
        Binding(
            get: { model.labelTitles.contains { $0.caseInsensitiveCompare(title) == .orderedSame } },
            set: { isOn in
                model.labelTitles.removeAll { $0.caseInsensitiveCompare(title) == .orderedSame }
                if isOn { model.labelTitles.append(title) }
            }
        )
    }
}
#endif
