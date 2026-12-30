import CriaKit
import SwiftUI

#if !os(macOS)
/// Quick add on iPhone and iPad, drawn as the open task card: a ring, the name, notes and subtasks. A field with a value is a
/// chip under them; one without is only an icon in the bar at the bottom, so an empty card stays quiet.
extension QuickAddSheet {
    private static let sideMargin: CGFloat = 20
    /// Between the ring and the text beside it.
    private static let ringGap: CGFloat = 12
    /// Where the text starts, in from the margin: past the ring.
    private static let textInset: CGFloat = Theme.checkSize + ringGap

    var cardForm: some View {
        VStack(spacing: 0) {
            cardFields
                // Its own height, whatever the sheet offers, or a short sheet would measure it squeezed.
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    // Not for a hair: each change resizes the sheet, which measures again.
                    if abs(height - fieldsHeight) > 1 { fieldsHeight = height }
                }
            // Any height iOS adds to the sheet goes here, so the bar always sits on the keyboard.
            Spacer(minLength: 0)
            bar.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                if abs(height - barHeight) > 1 { barHeight = height }
            }
        }
    }

    private var cardFields: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !queue.isEmpty { QuickAddQueueList(queue: $queue) }
            HStack(alignment: .top, spacing: Self.ringGap) {
                ring
                VStack(alignment: .leading, spacing: 6) {
                    QuickAddTitleField(
                        text: $line, tokens: parsed.tokens, overridden: picked, labelTint: labelTint,
                        returnKey: multiple ? .next : .done, focusRequest: titleFocusRequest, onReturn: returnPressed
                    )
                    // The field keeps room for a pill's rounded end; its text still lines up with the notes.
                    .padding(.horizontal, -QuickAddTitleField.sideInset)
                    TextField(
                        "Notes", text: $note, prompt: Text("Notes").foregroundStyle(Color(.mutedForeground)), axis: .vertical
                    )
                    .font(ReadingType.body)
                    .foregroundStyle(Color(.foreground).opacity(0.85))
                    .lineLimit(1...4)
                    .focused($focused, equals: .description)
                    cardSubtasks
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                setChips
                if multiple && queue.isEmpty {
                    Text("Return adds it to the list; send adds them all.").font(Theme.caption).foregroundStyle(Color(.mutedForeground))
                }
                addedLine
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(Color(.destructive)).font(Theme.caption)
                }
            }
            .padding(.leading, Self.textInset)
        }
        .padding(.horizontal, Self.sideMargin)
        // Clear of the grabber.
        .padding(.top, 24)
        .padding(.bottom, 8)
    }

    /// The new task's ring, in its priority's colour. There is nothing to complete yet, so it is only drawn.
    private var ring: some View {
        let colour = ThemeToken.priority(priority).map { Color($0) } ?? Color(.mutedForeground)
        return Circle()
            .strokeBorder(colour, lineWidth: 2)
            .background(colour.opacity(priority > 0 ? 0.16 : 0), in: Circle())
            .frame(width: Theme.checkSize, height: Theme.checkSize)
            .frame(height: QuickAddTitleField.lineHeight)
            .accessibilityHidden(true)
    }

    // MARK: Subtasks

    /// The subtasks typed so far, then the field for the next: Return adds it and keeps the field open.
    @ViewBuilder private var cardSubtasks: some View {
        if !subtasks.isEmpty || addingSubtask {
            VStack(spacing: 0) {
                ForEach(Array(subtasks.enumerated()), id: \.offset) { index, title in
                    subtaskRow {
                        Circle()
                            .strokeBorder(Color(.mutedForeground), lineWidth: 1.5)
                            .frame(width: Theme.subtaskCheckSize, height: Theme.subtaskCheckSize)
                            .accessibilityHidden(true)
                        Text(title).lineLimit(1)
                        Spacer(minLength: 4)
                        Button {
                            withMotion(.snappy) { _ = subtasks.remove(at: index) }
                        } label: {
                            Image(systemName: "xmark").font(.footnote).criaHitTarget()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color(.mutedForeground))
                        .accessibilityLabel("Remove subtask \(title)")
                    }
                    if index < subtasks.count - 1 || addingSubtask {
                        Rectangle().fill(Color(.border)).frame(height: 1)
                    }
                }
                if addingSubtask {
                    subtaskRow {
                        SubtaskPlusRing(target: Theme.subtaskCheckSize).foregroundStyle(Color(.primary))
                        TextField(
                            "New subtask", text: $subtaskLine, prompt: Text("New subtask").foregroundStyle(Color(.mutedForeground))
                        )
                        .focused($focused, equals: .subtask)
                        .submitLabel(.next)
                        .onSubmit(addSubtaskLine)
                    }
                }
            }
        }
    }

    private func subtaskRow(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 10) {
            content()
        }
        .font(Theme.rowTitle)
        .frame(minHeight: Theme.touchTarget)
    }

    // MARK: Chips

    /// The project, then only what is set. Tapping one changes it.
    private var setChips: some View {
        FlowChips(spacing: 8, lineSpacing: 12) {
            projectChip
            if !whenISO.isEmpty { QuickAddWhenChip(whenISO: whenISO) { pickerSheet = .when } }
            if !dueISO.isEmpty { QuickAddDateChip(dueISO: dueISO) { pickerSheet = .date } }
            if priority > 0 {
                priorityMenu {
                    CriaChip(
                        text: TableCells.priorityName(priority) ?? "Priority \(priority)", systemImage: TaskSymbol.priority,
                        tint: Color(.warningText)
                    )
                    .touchExpanded(vertical: 6)
                }
            }
            if !reminders.isEmpty { reminderMenu(asIcon: false) }
            ForEach(labelTitles, id: \.self) { title in
                Button { pickerSheet = .labels } label: {
                    CriaChip(text: title, systemImage: "tag", tint: labelTint(title)).touchExpanded(vertical: 6)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Edits the labels")
            }
            parsedChips
        }
        .environment(\.criaChipSize, .large)
    }

    private var projectChip: some View {
        let chip = resolveProjectChip(parsedProjectTitle: typedProjectTitle, projects: projects, projectLocalId: projectId)
        let dot = Color(hexString: chip.color)
        return Menu {
            Picker("Project", selection: projectPick) {
                ForEach(projects, id: \.localId) { Text($0.title).tag($0.localId) }
            }
        } label: {
            CriaChip(
                text: chip.title ?? "Project", systemImage: dot == nil ? "tray" : nil, dot: dot, tint: Color(.foreground),
                showsChevron: true
            )
            .touchExpanded(vertical: 6)
        }
        .accessibilityLabel("Project")
        .accessibilityValue(chip.title ?? "None")
    }

    private func priorityMenu(@ViewBuilder label: () -> some View) -> some View {
        Menu {
            Picker("Priority", selection: priorityPick) { priorityOptions }
        } label: {
            label()
        }
        .accessibilityLabel("Priority")
        .accessibilityValue(TableCells.priorityName(priority) ?? "None")
    }

    var priorityOptions: some View {
        ForEach(TableCells.priorityNames.indices, id: \.self) { level in
            Text(TableCells.priorityNames[level]).tag(level)
        }
    }

    private func reminderMenu(asIcon: Bool) -> some View {
        QuickAddReminderMenu(
            reminders: $reminders, hasDueDate: !dueISO.isEmpty, asIcon: asIcon, onCustom: { pickerSheet = .reminder }
        )
    }

    // MARK: Bar

    /// An icon for each field without a value, in the order Settings > New tasks > Quick add buttons sets, and one round button.
    private var bar: some View {
        HStack(spacing: 0) {
            if whenISO.isEmpty { barButton("Set when", systemImage: TaskSymbol.when) { pickerSheet = .when } }
            ForEach(preferences.custom.quickAddActions) { barField($0) }
            if !addingSubtask {
                Button {
                    addingSubtask = true
                    focused = .subtask
                } label: {
                    SubtaskPlusRing(target: Theme.subtaskCheckSize)
                        .foregroundStyle(Color(.mutedForeground))
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add subtask")
            }
            moreMenu
            Spacer(minLength: 4)
            roundButton
        }
        .padding(.leading, 10)
        .padding(.trailing, 12)
        .padding(.vertical, 6)
        // The icons are a fixed row: the largest text sizes would push the send button off it.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    @ViewBuilder private func barField(_ action: QuickAddAction) -> some View {
        switch action {
        case .date:
            if dueISO.isEmpty { barButton("Set deadline", systemImage: "flag") { pickerSheet = .date } }
        case .priority:
            if priority == 0 { priorityMenu { QuickAddBarIcon(systemImage: TaskSymbol.priority) } }
        case .reminders:
            if reminders.isEmpty { reminderMenu(asIcon: true) }
        case .labels:
            if labelTitles.isEmpty { barButton("Labels", systemImage: "tag") { pickerSheet = .labels } }
        }
    }

    private func barButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { QuickAddBarIcon(systemImage: systemImage) }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
    }

    /// Ramble takes the send button's place only on an untouched card. Not when tasks are added one after another: the
    /// card empties on each send, and a second tap would land on Ramble.
    private var offersRamble: Bool {
        onRamble != nil && aiStatus.isOfferable && aiStatus.notReadyMessage == nil && !hasUnsavedInput && !addAnother && !multiple
    }

    @ViewBuilder private var roundButton: some View {
        if offersRamble {
            Button { requestHandOff(.ramble) } label: {
                roundLabel("waveform", colour: Color(.primary), fill: Color(.primarySoft))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ramble")
        } else {
            Button(action: sendPressed) {
                roundLabel(
                    "arrow.up", colour: Color(.primaryForeground),
                    fill: canSend ? Color(.primary) : Color(.mutedForeground).opacity(0.4)
                )
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel(sendLabel)
        }
    }

    private func roundLabel(_ systemImage: String, colour: Color, fill: Color) -> some View {
        Image(systemName: systemImage)
            .font(.body.weight(.bold))
            .foregroundStyle(colour)
            .frame(width: Theme.touchTarget, height: Theme.touchTarget)
            .background(fill, in: Circle())
    }
}
#endif
