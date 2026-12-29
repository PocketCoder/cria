import CriaKit
import SwiftUI

/// Keeps what is typed until it is added or thrown away. Stored as it changes, because neither quitting the Mac app nor
/// iOS ending a suspended app tells a view first. Text that came with a link is not stored: it would replace the draft.
extension QuickAddSheet {
    var draft: QuickAddDraft {
        var draft = QuickAddDraft()
        draft.line = line
        draft.note = note
        draft.subtasks = subtasks
        draft.subtaskLine = subtaskLine
        draft.dueISO = dueISO
        draft.whenISO = startISO
        draft.priority = priority
        draft.labelTitles = labelTitles
        draft.reminders = reminders
        draft.pickedProjectId = picked.contains(.project) ? projectId : nil
        draft.queue = queue.map(\.item)
        return draft
    }

    func storeDraft(_ draft: QuickAddDraft) {
        if draftIsLive { draft.save() }
    }

    /// The text was added, or the user chose to lose it. Nothing is stored after this: the sheet is closing.
    func discardDraft() {
        if draftIsLive { QuickAddDraft.clear() }
        draftIsLive = false
    }

    /// Puts back what was left last time, over the day and project this sheet was opened with where it has its own.
    func restoreDraft() {
        guard initialLine.isEmpty, !draftIsLive else { return }
        draftIsLive = true
        guard let draft = QuickAddDraft.load() else { return }
        // The values below already include what the typed line sets.
        skipNextFollow = !draft.line.isEmpty
        line = draft.line
        note = draft.note
        subtasks = draft.subtasks
        subtaskLine = draft.subtaskLine
        addingSubtask = !draft.subtaskLine.isEmpty
        startISO = draft.whenISO
        priority = draft.priority
        labelTitles = draft.labelTitles
        reminders = draft.reminders
        if !draft.dueISO.isEmpty { dueISO = draft.dueISO }
        // A task whose project has gone from this device cannot be added.
        queue = draft.queue.filter { item in projects.contains { $0.localId == item.input.projectLocalId } }
            .map { QueuedQuickAdd(item: $0) }
        let typed = parseQuickAddTask(draft.line, options: parseOptions).projectTitle
            .flatMap { findProject(titled: $0, in: projects)?.localId }
        if let project = draft.pickedProjectId, projects.contains(where: { $0.localId == project }) {
            projectId = project
            picked.insert(.project)
        } else if let typed {
            projectId = typed
        }
    }
}
