import CriaKit
import SwiftUI

#if os(iOS)
/// Add subtask from a board card's or a Gantt bar's quick actions, where there is no open card to type in: the parent's
/// name, what has been added so far, and the open card's own field. Return adds one and keeps the field for the next.
struct SubtaskSheet: View {
    let services: AppServices
    let parentLocalId: String
    let parentTitle: String
    let onSubtask: (TaskRecord) -> Void
    /// A save that fails as the sheet goes away, when it can no longer show the reason itself.
    let onFailure: (String) -> Void
    @State private var title = ""
    @State private var added: [TaskRecord] = []
    @State private var error: String?
    @State private var height: CGFloat = 160
    @FocusState private var typing: Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(parentTitle).font(Theme.headline).lineLimit(2).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 12)
                    Button("Done") { if create() { dismiss() } }
                        .fontWeight(.semibold)
                        .frame(minHeight: Theme.touchTarget)
                }
                .padding(.horizontal, 10)
                ForEach(added, id: \.localId) { subtask in
                    HStack(spacing: Theme.checkGap) {
                        Circle()
                            .strokeBorder(Color(.mutedForeground), lineWidth: 2)
                            .frame(width: Theme.subtaskCheckSize, height: Theme.subtaskCheckSize)
                            .frame(width: Theme.checkTarget, height: Theme.checkTarget)
                            .accessibilityHidden(true)
                        Text(subtask.title).font(Theme.rowTitle).lineLimit(1)
                    }
                }
                HStack(spacing: Theme.checkGap) {
                    SubtaskPlusRing().foregroundStyle(Color(.primary))
                    TextField("New subtask", text: $title)
                        .font(Theme.rowTitle)
                        .frame(minHeight: Theme.touchTarget)
                        .focused($typing)
                        .submitLabel(.next)
                        .onSubmit(submit)
                }
                if let error {
                    Text(error).font(Theme.caption).foregroundStyle(Color(.destructive)).padding(.leading, Theme.checkTarget)
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 20)
            .padding(.bottom, 12)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { measured in
                if abs(measured - height) > 1 { height = measured }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .tint(Color(.primary))
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color(.cell))
        .onAppear { typing = true }
        .onDisappear { if !create(), let error { onFailure(error) } }
    }

    /// Return on an empty field is finished with, as in the open card.
    private func submit() {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            dismiss()
            return
        }
        create()
        Task { @MainActor in typing = true }
    }

    /// Saves what is typed, read as quick add reads it ("Icing tomorrow !2"). False, with the text kept, when it failed.
    @discardableResult
    private func create() -> Bool {
        let line = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return true }
        do {
            let subtask = try services.store.createSubtask(parentLocalId: parentLocalId, parsed: parseQuickAddLine(line))
            added.append(subtask)
            title = ""
            error = nil
            onSubtask(subtask)
            return true
        } catch let failure {
            error = ErrorMessage.text(for: failure)
            return false
        }
    }
}

/// A dashed ring where the next subtask's own will be.
struct SubtaskPlusRing: View {
    /// The width and height it takes up: that of the circles it lines up under.
    var target = Theme.checkTarget

    var body: some View {
        Image(systemName: "plus")
            .font(.system(size: 10, weight: .bold))
            .frame(width: Theme.subtaskCheckSize, height: Theme.subtaskCheckSize)
            .overlay { Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 2.5])) }
            .frame(width: target, height: target)
            .accessibilityHidden(true)
    }
}
#endif
