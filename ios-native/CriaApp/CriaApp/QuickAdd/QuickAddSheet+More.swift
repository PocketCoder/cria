import CriaKit
import SwiftUI

#if !os(macOS)
/// The "•••" menu: the fields the user left out of the bar, and what is needed less often.
extension QuickAddSheet {
    var moreMenu: some View {
        Menu {
            let hidden = QuickAddAction.allCases.filter { !preferences.custom.quickAddActions.contains($0) }
            if !hidden.isEmpty {
                Section {
                    ForEach(hidden) { hiddenAction($0) }
                }
            }
            Toggle("Add several tasks", systemImage: "list.bullet", isOn: $model.multiple)
            Toggle("Keep open after adding", isOn: $model.addAnother)
            if onPhoto != nil {
                Button("List from photo", systemImage: "camera") { requestHandOff(.photo) }
            }
            // Closing keeps what is typed for next time, so there has to be a way to be rid of it.
            if model.hasUnsavedInput {
                Button("Clear", systemImage: "trash", role: .destructive) {
                    model.clear()
                    focusTitle()
                }
            }
            Section("Type to set") {
                if let hint = syntaxHint { Text(hint) }
                if preferences.custom.detectDates { Text("remind day before at 9am") }
            }
        } label: {
            QuickAddBarIcon(systemImage: "ellipsis")
        }
        .accessibilityLabel("More options")
    }

    @ViewBuilder
    private func hiddenAction(_ action: QuickAddAction) -> some View {
        switch action {
        case .date:
            Button("Due date", systemImage: TaskSymbol.due) { pickerSheet = .date }
        case .priority:
            Picker(selection: $model.pickedPriority) {
                priorityOptions
            } label: {
                Label("Priority", systemImage: TaskSymbol.priority)
            }
            .pickerStyle(.menu)
        case .reminders:
            Button("Reminder", systemImage: "bell") { pickerSheet = .reminder }
        case .labels:
            Button("Labels", systemImage: "tag") { pickerSheet = .labels }
        }
    }
}

extension QuickAddSheet {
    /// "+project  *label  @person  !1–5  ·  tomorrow 5pm" with the prefixes of the user's Quick Add Magic mode
    /// (Todoist mode reads "#project  @label  +person"). Nil while the magic is off.
    var syntaxHint: String? {
        guard let prefixes = mode.prefixes else { return nil }
        let symbols = "\(prefixes.label)labels, \(prefixes.priority)priority, \(prefixes.project)project, \(prefixes.assignee)people"
        return preferences.custom.detectDates ? "Dates, " + symbols : symbols.prefix(1).uppercased() + symbols.dropFirst()
    }
}
#endif
