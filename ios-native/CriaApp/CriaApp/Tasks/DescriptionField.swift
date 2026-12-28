import CriaKit
import Observation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The task screen's inline description: the editor's controller and what was last saved. TaskDetailView owns it, so
/// it outlives the lazily created Form row. Saves when editing ends, when a task checkbox is toggled outside editing,
/// and when the host calls `save()` (leaving the screen, going to the background, expanding).
@MainActor @Observable
final class DescriptionDraft {
    let controller = EditorController()
    /// Drives the "Add description" placeholder.
    private(set) var isEmpty = true
    /// The stored description the editor last showed or saved, handed to the full-screen editor.
    @ObservationIgnored private(set) var baselineHTML = ""
    @ObservationIgnored private var baseline = RichDocument(html: "")
    /// The user changed the text since the last save.
    @ObservationIgnored private var dirty = false
    /// The task is being deleted: nothing may be saved onto it.
    @ObservationIgnored private var closed = false
    /// False when the write failed (the host shows why).
    private let onSave: (String) -> Bool

    /// One line while empty, like a placeholder; three as soon as there is text, then it grows with the text.
    nonisolated static func minHeight(empty: Bool) -> CGFloat {
        ceil(PlatformFont.bodyLineHeight * (empty ? 1 : 3)) + 12
    }

    init(onSave: @escaping (String) -> Bool) {
        self.onSave = onSave
        controller.onChange = { [weak self] in self?.edited() }
        controller.onEndEditing = { [weak self] in self?.save() }
    }

    private func edited() {
        dirty = true
        let empty = (controller.textView?.storage.length ?? 0) == 0
        if empty != isEmpty { isEmpty = empty }
        // A checkbox tapped while not editing ends no editing session, so save now.
        if !controller.isEditing { save() }
    }

    /// False when there is text that could not be saved: it stays in the editor, still unsaved, for the next try.
    @discardableResult
    func save() -> Bool {
        // No document means the text view is gone without a capture: leave the stored description alone.
        guard dirty, !closed, let document = controller.currentDocument() else { return true }
        if document != baseline {
            let html = document.blocks.isEmpty ? "" : document.html()
            guard onSave(html) else { return false }
            baseline = document
            baselineHTML = html
        }
        dirty = false
        return true
    }

    /// Takes over text the full-screen editor could not save, as unsaved changes here.
    func restore(_ html: String) {
        controller.load(html)
        isEmpty = html.isEmpty
        dirty = true
    }

    /// The stored description changed (a pull, another device, the full-screen editor). Show it, unless the user has
    /// unsaved changes here, which win and are saved when editing ends.
    func follow(_ html: String) {
        let incoming = RichDocument(html: html)
        guard !dirty, incoming != baseline else { return }
        baseline = incoming
        baselineHTML = html
        isEmpty = incoming.blocks.isEmpty
        // A no-op while the row is off screen; its next text view loads the stored description.
        controller.load(html)
    }

    /// Ends editing and saves, before the full-screen editor opens on the same text. False when that failed.
    func finishEditing() -> Bool {
        controller.textView?.unfocus()
        return save()
    }

    func close() {
        closed = true
        dirty = false
    }

    /// The delete failed: the task stays, and so does saving.
    func reopen() {
        closed = false
    }
}

/// The description row: the rich text editor, editable in place, sized to its text (at least three lines), with an
/// Expand button for the full-screen editor. Links open on tap while not editing.
struct DescriptionField: View {
    let services: AppServices
    let taskLocalId: String
    let html: String
    let draft: DescriptionDraft
    let onExpand: () -> Void
    /// What the text needs at the current width, as the editor last reported it.
    @State private var measured: CGFloat = 0
    private var height: CGFloat { max(measured, DescriptionDraft.minHeight(empty: draft.isEmpty)) }
    #if os(macOS)
    @State private var focused = false
    #endif

    /// Down from the top of the editor to its text: the Mac's formatting bar sits above it while editing.
    private var placeholderInset: CGFloat {
        #if os(macOS)
        focused ? 36 : 6
        #else
        6
        #endif
    }

    var body: some View {
        #if os(macOS)
        macBox
        #else
        HStack(alignment: .top, spacing: 8) {
            editor
            // Beside the text rather than on a row of its own, so an empty description is one line tall.
            Button(action: onExpand) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(Theme.caption)
                    .frame(width: 32, height: 32)
                    .criaHitTarget(drawn: 32, keepsLayout: true)
            }
            .buttonStyle(.borderless)
            .macPointer()
            .accessibilityLabel("Expand description")
        }
        #endif
    }

    private var editor: some View {
        EditorHost(
            services: services, taskLocalId: taskLocalId, initialHTML: html, controller: draft.controller,
            inlineHeight: height, onHeightChange: { measured = $0 }, barOnlyWhileEditing: true
        )
        .overlay(alignment: .topLeading) {
            if draft.isEmpty {
                Text(Self.placeholder)
                    .foregroundStyle(Color(.mutedForeground))
                    .padding(.top, placeholderInset)
                    .allowsHitTesting(false)
            }
        }
    }

    #if os(macOS)
    private static var placeholder: LocalizedStringKey { "Add notes, links or a checklist" }

    /// The inspector's description box: the formatting bar over the text, with a 1pt `primary` ring and a 3pt
    /// llama-500 halo at 25% while the editor has the keyboard.
    private var macBox: some View {
        editor
            .padding(.horizontal, 8)
            .padding(.bottom, 6)
            .background(MacTheme.card, in: RoundedRectangle(cornerRadius: Theme.controlRadius))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.controlRadius)
                    .strokeBorder(focused ? Color(.primary) : Color(.border), lineWidth: focused ? 1 : 0.5)
            }
            .overlay {
                if focused {
                    RoundedRectangle(cornerRadius: Theme.controlRadius)
                        .stroke(Color(.llama500).opacity(0.25), lineWidth: 3)
                        .padding(-2)
                        .allowsHitTesting(false)
                }
            }
            .animation(.easeOut(duration: 0.15), value: focused)
            .modifier(MacEditorFocusReader(controller: draft.controller, focused: $focused))
    }
    #else
    private static var placeholder: LocalizedStringKey { "Add description" }
    #endif
}
