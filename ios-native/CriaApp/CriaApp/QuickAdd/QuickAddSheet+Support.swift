import CriaKit
import SwiftUI

extension QuickAddSheet {
    /// Plain text as a paragraph, escaped, with line breaks kept.
    static func paragraphHTML(_ text: String) -> String {
        let escaped = text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\n", with: "<br>")
        return "<p>\(escaped)</p>"
    }
}

extension QuickAddSheet {
    /// The chips for what the typed line sets that no picker holds: a repeat (and whether it counts from completion)
    /// and, with the expanded syntax, the end date from `{deadline}`, `9-10am` or `for 1h`.
    @ViewBuilder var parsedChips: some View {
        let result = parsed
        if result.repeatAfter != nil || result.repeatMode != nil {
            CriaChip(
                text: result.repeatMode == 2 ? "Repeats after done" : "Repeats", systemImage: "repeat",
                tint: Color(.mutedForeground)
            )
        }
        if let end = result.endDate {
            CriaChip(
                text: "Ends " + DueDates.label(end, now: Date(), display: dateDisplay), systemImage: "flag.checkered",
                tint: Color(.mutedForeground)
            )
        }
    }
}

extension QuickAddSheet {
    /// The label's own colour, darkened or lightened until it reads, as on task rows. The info blue for a label that has
    /// no colour or does not exist yet.
    func labelTint(_ title: String) -> Color {
        let label = allLabels.first { $0.title.caseInsensitiveCompare(title) == .orderedSame }
        return LegibleTint.chip(label?.hexColor, scheme: colorScheme) ?? Color(.infoText)
    }

    var addedLine: some View {
        Group {
            if let addedTitle {
                Text(addedTitle).font(Theme.caption).foregroundStyle(Color(.mutedForeground))
            }
        }
    }
}

/// The sheets quick add gives way to.
enum QuickAddHandOff {
    case ramble, photo
}

extension QuickAddSheet {
    /// Something typed or queued that closing would throw away.
    var hasUnsavedInput: Bool { !draft.isEmpty }

    /// Goes to Ramble or List from photo, asking first when that would lose something.
    func requestHandOff(_ next: QuickAddHandOff) {
        if hasUnsavedInput { pendingHandOff = next } else { handOff(next) }
    }

    func handOff(_ next: QuickAddHandOff) {
        discardDraft()
        #if os(macOS)
        // The Mac panel swaps itself to the other screen, so only a sheet is closed first.
        if onClose == nil { closeSheet() }
        #else
        closeSheet()
        #endif
        switch next {
        case .ramble: onRamble?()
        case .photo: onPhoto?()
        }
    }
}

/// Asks before Ramble or List from photo replaces quick add. An alert, as a dialog would hang off the whole sheet.
struct QuickAddDiscardAlert: ViewModifier {
    @Binding var pending: QuickAddHandOff?
    let queued: Int
    let onDiscard: (QuickAddHandOff) -> Void

    func body(content: Content) -> some View {
        content.alert(
            queued > 0 ? "Discard your task list?" : "Discard this task?",
            isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending
        ) { next in
            Button("Discard", role: .destructive) { onDiscard(next) }
            Button("Keep editing", role: .cancel) {}
        } message: { _ in
            Text(queued > 0 ? "The queued tasks have not been added yet." : "It has not been added yet.")
        }
    }
}

enum QuickAddFocus: Hashable {
    case title, description, subtask
}
