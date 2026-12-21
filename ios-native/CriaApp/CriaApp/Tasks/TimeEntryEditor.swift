import CriaKit
import SwiftUI

/// Add time by hand, or correct an entry's start, end and note. A running timer's end stays open.
struct TimeEntryEditor: View {
    let services: AppServices
    /// Nil adds a new entry.
    let entry: TimeEntry?
    var onSaved: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TimeEntryDraft
    @State private var busy = false
    @State private var errorMessage: String?

    init(services: AppServices, taskServerId: Int, entry: TimeEntry?, onSaved: @escaping () -> Void) {
        self.services = services
        self.entry = entry
        self.onSaved = onSaved
        let initial = entry.flatMap { TimeEntryDraft(editing: $0, taskId: taskServerId) }
            ?? TimeEntryDraft.ending(taskId: taskServerId)
        _draft = State(initialValue: initial)
    }

    private var problem: String? { draft.problem() }

    var body: some View { sheetContent.macSheetFrame(width: 440, height: 380) }

    @ViewBuilder private var sheetContent: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Start", selection: $draft.start, in: ...Date())
                    if let end = draft.end {
                        DatePicker("End", selection: Binding(get: { end }, set: { draft.end = $0 }), in: ...Date())
                        LabeledContent("Duration", value: TimeTotals.short(max(0, end.timeIntervalSince(draft.start))))
                    } else {
                        LabeledContent("End", value: "Running")
                    }
                }
                Section("Note") {
                    CriaTextField("What you worked on", text: $draft.comment, axis: .vertical)
                }
                if let message = errorMessage ?? problem {
                    Section { Text(message).font(Theme.caption).foregroundStyle(Color(.destructive)) }
                }
            }
            .criaSurface()
            .navigationTitle(entry == nil ? "Add time" : "Edit time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }.disabled(busy || problem != nil)
                }
            }
        }
    }

    private func save() async {
        busy = true
        defer { busy = false }
        do {
            if let entry {
                try await services.api.updateTimeEntry(id: entry.id, draft)
            } else {
                try await services.api.createTimeEntry(draft)
            }
            onSaved()
            dismiss()
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }
}
