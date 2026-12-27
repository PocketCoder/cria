import CriaKit
import SwiftUI

/// The "•••" menu holding the quick-add actions the user moved out of the chip row.
extension QuickAddSheet {
    var moreMenu: some View {
        Menu {
            let hidden = QuickAddAction.allCases.filter { !preferences.custom.quickAddActions.contains($0) }
            if !hidden.isEmpty {
                Section {
                    ForEach(hidden) { hiddenAction($0) }
                }
            }
            Toggle("Keep open after adding", isOn: $addAnother)
            if onPhoto != nil {
                Button("List from photo", systemImage: "camera") { requestHandOff(.photo) }
            }
            // Closing keeps what is typed for next time, so there has to be a way to be rid of it.
            if hasUnsavedInput {
                Button("Clear", systemImage: "trash", role: .destructive) {
                    queue = []
                    startNext(added: nil)
                }
            }
            Section("Type to set") {
                if let hint = syntaxHint { Text(hint) }
                if preferences.custom.detectDates { Text("remind day before at 9am") }
            }
        } label: {
            CriaChip(text: "•••", tint: Color(.mutedForeground))
        }
        .macChipMenu()
        .accessibilityLabel("More options")
    }

    @ViewBuilder
    private func hiddenAction(_ action: QuickAddAction) -> some View {
        switch action {
        case .date:
            Button("Deadline", systemImage: "flag") { pickerSheet = .date }
        case .priority:
            Picker(selection: priorityPick) {
                ForEach(0...5, id: \.self) { Text($0 == 0 ? "No priority" : "Priority \($0)").tag($0) }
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

    /// "New task · Inbox": where the task will go, following a typed `+project` or the picker.
    var sheetHeader: some View {
        let target = projectId.isEmpty ? baseProjectId : projectId
        let name = projects.first { $0.localId == target }?.title
        return HStack(spacing: 6) {
            Text("New task").fontWeight(.semibold).foregroundStyle(Color(.foreground))
            if let name {
                Text("\u{00B7}").foregroundStyle(Color(.mutedForeground))
                Text(name).foregroundStyle(Color(.mutedForeground)).lineLimit(1)
            }
        }
        .font(Theme.rowSubtitle)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
