import CriaKit
import SwiftUI

#if os(macOS)
/// The Mac quick-add panel's layout (`QuickAddPanel`): a 20pt priority ring, the line in SF 20/28 with its parsed
/// tokens tinted in place, the chips row, a hint and a footer with Ramble, From photo and Add task. Same state and
/// actions as the sheet.
extension QuickAddSheet {
    var panelForm: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                if !model.queue.isEmpty { QuickAddQueueList(queue: $model.queue) }
                HStack(spacing: 12) {
                    QuickAddPriorityRing(priority: model.priority)
                    tintedField
                }
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Notes", text: $model.note, axis: .vertical)
                        .font(.system(size: 13))
                        .foregroundStyle(MacTheme.label2)
                        .lineLimit(1...4)
                        .focused($focused, equals: .description)
                    subtaskSection
                    panelChips
                    panelHint
                    addedLine
                    if let errorMessage = model.errorMessage {
                        Text(errorMessage).foregroundStyle(Color(.destructive)).font(.system(size: 12))
                    }
                }
                .padding(.leading, 32)
            }
            .padding(EdgeInsets(top: 18, leading: 18, bottom: 14, trailing: 18))
            Divider()
            panelFooter
        }
        .textFieldStyle(.plain)
        .focusEffectDisabled()
        .onExitCommand { closeSheet() }
    }

    /// The single-line field, with each recognised token's span tinted at 14% behind the typed text. The tint is a
    /// copy of the line drawn underneath in the same font with clear glyphs, so it lines up with what is typed.
    private var tintedField: some View {
        ZStack(alignment: .leading) {
            if model.parsedSomething {
                Text(tokenUnderlay)
                    .font(.system(size: 20))
                    .lineLimit(1)
                    .fixedSize()
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            TextField("Buy milk tomorrow *errand !2", text: $model.line)
                .font(.system(size: 20))
                .focused($focused, equals: .title)
                .onSubmit(returnPressed)
        }
        .frame(minHeight: 28)
        .clipped()
    }

    private var tokenUnderlay: AttributedString {
        var output = AttributedString()
        for token in model.parsed.tokens {
            var piece = AttributedString(token.text)
            piece.foregroundColor = .clear
            if let tint = tokenTint(token.kind) { piece.backgroundColor = tint.opacity(0.14) }
            output += piece
        }
        return output
    }

    private func tokenTint(_ kind: QuickAddTokenKind) -> Color? {
        switch kind {
        case .label(let title): return labelTint(title)
        case .project: return Color(.primary)
        case .priority: return Color(.warningText)
        case .date, .deadline, .duration: return Color(.foreground)
        default: return nil
        }
    }

    /// "Type *label, +project, !1–5 or a day like tomorrow.", the syntax in monospaced text, in grey with the rest.
    private var panelHint: some View {
        let label = Self.hintToken("*label")
        let project = Self.hintToken("+project")
        let bang = Self.hintToken("!1–5")
        let day = Self.hintToken("tomorrow")
        return Text("Type \(label), \(project), \(bang) or a day like \(day).")
            .font(.system(size: 12))
            .foregroundStyle(MacTheme.label2)
            // Lets a drag through to the panel's background, which moves it.
            .allowsHitTesting(false)
    }

    private static func hintToken(_ token: String) -> Text {
        Text(token).font(.system(size: 12, design: .monospaced)).foregroundStyle(Color(.foreground))
    }

    private var panelFooter: some View {
        HStack(spacing: 8) {
            if onRamble != nil, aiStatus.isOfferable {
                Button { requestHandOff(.ramble) } label: { Label("Ramble", systemImage: "mic") }
                    .macGlassButton()
                    .disabled(aiStatus.notReadyMessage != nil)
            }
            if onPhoto != nil {
                Button { requestHandOff(.photo) } label: { Label("From photo", systemImage: "photo") }
                    .macGlassButton()
            }
            multipleToggle.controlSize(.small)
            Spacer(minLength: 8)
            Text("esc to close").font(.system(size: 12)).foregroundStyle(MacTheme.label3)
            Button(action: sendPressed) {
                Text(model.queue.isEmpty && !model.multiple ? "Add task ↩" : "\(model.sendLabel) ↩")
                    .padding(.horizontal, 4)
                    .frame(height: 30)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!model.canSend)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }

    var multipleToggle: some View {
        Button { model.multiple.toggle() } label: {
            Image(systemName: "list.bullet")
                .font(.body.weight(.semibold))
                .frame(width: Theme.roundButton, height: Theme.roundButton)
                .foregroundStyle(model.multiple ? Color(.primaryForeground) : Color(.primary))
                .background(model.multiple ? Color(.primary) : Color(.primarySoft), in: Circle())
        }
        .buttonStyle(.plain)
        .macPointer()
        .sensoryFeedback(.selection, trigger: model.multiple)
        .accessibilityLabel("Add several tasks")
        .accessibilityAddTraits(model.multiple ? .isSelected : [])
    }

    /// The subtasks typed for this task, then a field for the next one: Return adds it and keeps the field open.
    @ViewBuilder var subtaskSection: some View {
        ForEach(Array(model.subtasks.enumerated()), id: \.offset) { index, title in
            HStack(spacing: 8) {
                Image(systemName: "arrow.turn.down.right").font(.caption).foregroundStyle(Color(.mutedForeground))
                    .accessibilityHidden(true)
                Text(title).font(Theme.rowSubtitle).lineLimit(1)
                Spacer(minLength: 4)
                Button {
                    withMotion(.snappy) { _ = model.subtasks.remove(at: index) }
                } label: {
                    Image(systemName: "xmark").frame(width: 28, height: 28).criaHitTarget(drawn: 28, keepsLayout: true)
                }
                .buttonStyle(.borderless)
                .macPointer()
                .foregroundStyle(Color(.mutedForeground))
                .accessibilityLabel("Remove subtask \(title)")
            }
        }
        if model.addingSubtask {
            HStack(spacing: 8) {
                Image(systemName: "arrow.turn.down.right").font(.caption).foregroundStyle(Color(.mutedForeground))
                    .accessibilityHidden(true)
                TextField("Subtask", text: $model.subtaskLine)
                    .font(Theme.rowSubtitle)
                    .focused($focused, equals: .subtask)
                    .submitLabel(.next)
                    .onSubmit(addSubtaskLine)
            }
        } else {
            Button {
                model.addingSubtask = true
                focused = .subtask
            } label: {
                Label("Add subtask", systemImage: "plus").font(.system(size: 13, weight: .medium))
            }
            .buttonStyle(.borderless)
            .macPointer()
            .foregroundStyle(Color(.primary))
            .macHoverable()
        }
    }
}

/// The 20pt ring before the field: grey with no priority, the priority's colour once one is set.
struct QuickAddPriorityRing: View {
    let priority: Int

    var body: some View {
        Circle()
            .strokeBorder(ThemeToken.priority(priority).map { Color($0) } ?? MacTheme.label3, lineWidth: 1.5)
            .frame(width: 20, height: 20)
            .accessibilityHidden(true)
    }
}

extension View {
    /// The footer's secondary buttons: bordered, so the accent tint stays on the text. The macOS 26 glass style
    /// took the window's purple tint as a solid fill and competed with Add task.
    func macGlassButton() -> some View {
        buttonStyle(.bordered)
    }
}
#endif
