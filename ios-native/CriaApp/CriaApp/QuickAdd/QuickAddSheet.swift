import CriaKit
import SwiftUI

/// Quick add: one line of text with Quick Add Magic, and pickers that stay in step with the
/// parsed tokens (`followParsed`) until one is set by hand, after which the picker wins. Creates the task through the
/// store, so it is saved locally at once. "Add another" keeps the sheet (and project) for the next task.
struct QuickAddSheet: View {
    let services: AppServices
    let contextProjectId: String?
    /// Text to start with, e.g. from a `cria://add?title=` link.
    var initialLine = ""
    /// Day to start with as the due date, e.g. from "Nothing planned" on Upcoming.
    var initialDueDate: Date?
    /// Hand off to the Ramble or photo sheet. The parent dismisses this sheet and presents the other.
    var onRamble: (() -> Void)?
    var onPhoto: (() -> Void)?
    #if os(macOS)
    /// Set when the sheet is hosted in the Mac quick-add panel, which has no sheet to dismiss: closes the panel.
    var onClose: (() -> Void)?
    #endif
    @Environment(\.dismiss) var dismiss
    @Environment(\.preferences) var preferences
    @Environment(\.dateDisplay) var dateDisplay
    @Environment(\.colorScheme) var colorScheme
    @AppStorage("cria.quickAddMagicMode") private var modeRaw = QuickAddMagicMode.default.rawValue
    @State var model = QuickAddModel()
    @State var pickerSheet: QuickAddPickerSheet?
    /// Ramble or the photo sheet, waiting for the user to agree to lose what is here.
    @State var pendingHandOff: QuickAddHandOff?
    @FocusState var focused: QuickAddFocus?
    #if !os(macOS)
    /// Heights of the fields and of the bar below them, so the sheet hugs them above the keyboard.
    @State var fieldsHeight: CGFloat = 150
    @State var barHeight: CGFloat = 56
    #endif
    /// Bumped to put the caret in the task name (a UIKit field on iOS, so not driven by `focused`).
    @State var titleFocusRequest = 0

    var mode: QuickAddMagicMode { QuickAddMagicMode(rawValue: modeRaw) ?? .default }
    private var reading: QuickAddModel.Reading {
        let custom = preferences.custom
        return QuickAddModel.Reading(mode: mode, detectDates: custom.detectDates, expanded: custom.expandedQuickAdd)
    }
    var aiStatus: AIStatus { AIStatus.shared }

    var body: some View {
        form
        .modifier(QuickAddDiscardAlert(pending: $pendingHandOff, queued: model.queue.count, onDiscard: handOff))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .presentationDragIndicator(.visible)
        .onAppear(perform: load)
        .onChange(of: reading) { _, latest in model.reading = latest }
        .onChange(of: model.draft) { _, latest in model.storeDraft(latest) }
        .onChange(of: model.line) { old, new in
            if model.lineEdited(from: old, to: new) { returnPressed() }
        }
        .onChange(of: model.dueISO) { old, new in model.dueChanged(from: old, to: new) }
        .sheet(item: $pickerSheet, onDismiss: { focusTitle() }, content: { which in
            QuickAddPickerSheetView(
                which: which, services: services, dueISO: model.dueISO, labelTitles: $model.labelTitles, reminders: $model.reminders,
                onDue: { model.setDue($0) }, startISO: model.startISO, onStart: { model.startISO = $0 }
            )
        })
        #if !os(macOS)
        // One fitted height only: with a taller detent available, iOS moves the sheet up to it as soon as the
        // keyboard opens, which left a screen of empty space above the keyboard.
        .presentationDetents([.height(fieldsHeight + barHeight)])
        #endif
        // Solid, so nothing behind the sheet (the + button's glow, list rows) shows through the glass. The card
        // fill, as the open task card wears, so the sheet reads as a card lifted off the canvas.
        .presentationBackground(Color(.cell))
        // Queued tasks would be lost to a swipe down; send adds them, Clear throws them away.
        .interactiveDismissDisabled(!model.queue.isEmpty)
        .task { await aiStatus.refresh() }
        .task { await adoptServerDefault() }
    }

    private var form: some View {
        #if os(macOS)
        panelForm
        #else
        cardForm
        #endif
    }

    /// Closes the Mac panel when hosted in one, else dismisses the sheet.
    func closeSheet() {
        #if os(macOS)
        if let onClose {
            onClose()
            return
        }
        #endif
        dismiss()
    }

    /// Starts on the server's default project once it answers.
    private func adoptServerDefault() async {
        if let serverId = await services.defaultProjectServerId() { model.adoptDefaultProject(serverId: serverId) }
    }

    private func load() {
        model.reading = reading
        model.load(
            from: services.store, contextProjectId: contextProjectId, initialLine: initialLine, initialDueDate: initialDueDate
        )
        focusTitle()
    }

    /// Puts the caret in the task name.
    func focusTitle() {
        #if canImport(UIKit)
        focused = nil
        titleFocusRequest += 1
        #else
        focused = .title
        #endif
    }

    func returnPressed() { finish(model.returnPressed(in: services.store)) }

    func sendPressed() { finish(model.send(to: services.store)) }

    private func finish(_ outcome: QuickAddModel.Outcome) {
        switch outcome {
        case .stay: break
        case .next: focusTitle()
        case .close: closeSheet()
        }
    }

    /// Return in the subtask field: stays there for the next one; an empty Return goes back to the task name.
    func addSubtaskLine() {
        guard model.addSubtaskLine() else { return focusTitle() }
        // Return ends editing; take the focus back for the next subtask.
        Task { @MainActor in focused = .subtask }
    }
}
