import CriaKit
import SwiftUI

/// Colours the typed line by what each part became. A token whose field was then set with a picker is struck
/// through: the picker's value is the one that is saved.
enum QuickAddPreview {
    static func highlighted(_ result: QuickAddResult, overridden: Set<QuickAddField> = []) -> AttributedString {
        var output = AttributedString()
        for token in result.tokens {
            var piece = AttributedString(token.text)
            if let field = field(for: token.kind), overridden.contains(field) {
                piece.foregroundColor = Color(.mutedForeground)
                piece.strikethroughStyle = Text.LineStyle(pattern: .solid)
            } else if let tint = tint(for: token.kind) {
                piece.foregroundColor = tint
                piece.font = Theme.rowTitle.weight(.semibold)
            }
            output += piece
        }
        return output
    }

    static func field(for kind: QuickAddTokenKind) -> QuickAddField? {
        switch kind {
        case .date, .duration: return .due
        case .priority: return .priority
        case .project: return .project
        default: return nil
        }
    }

    static func tint(for kind: QuickAddTokenKind) -> Color? {
        switch kind {
        case .text: return nil
        case .date, .deadline, .duration: return Color(.foreground)
        case .priority: return Color(.warningText)
        case .label: return Color(.infoText)
        case .assignee: return Color(.primary)
        case .project: return Color(.primary)
        case .recurrence: return Color(.mutedForeground)
        case .reminder: return Color(.primary)
        }
    }
}

/// Quick add shows the Ramble or photo sheet in its place, so the parent holds all three.
private enum AddSheet: Identifiable {
    case quickAdd, ramble, photo
    var id: Int { hashValue }
}

/// Adds the floating + button that opens quick add, for the screens that list tasks.
struct QuickAddButton: ViewModifier {
    let services: AppServices
    var contextProjectId: String?
    /// Today lists tasks by their deadline, so one added there starts with today's or it would not show.
    var dueToday = false
    @State private var sheet: AddSheet?
    @Environment(UndoCenter.self) private var undo: UndoCenter?
    /// Nil on screens without multi-select. While selecting, the bulk actions own the bottom of the screen.
    @Environment(TaskSelection.self) private var selection: TaskSelection?
    private var aiStatus: AIStatus { AIStatus.shared }

    func body(content: Content) -> some View {
        addControl(content)
            .task { await aiStatus.refresh() }
            .sheet(item: $sheet) { which in
                switch which {
                case .quickAdd:
                    QuickAddSheet(
                        services: services, contextProjectId: contextProjectId, initialDueDate: dueToday ? Date() : nil,
                        onRamble: { handOff(.ramble) }, onPhoto: { handOff(.photo) }
                    )
                case .ramble:
                    RambleSheet(services: services)
                case .photo:
                    ShoppingPhotoSheet(services: services)
                }
            }
    }

    /// A floating + on iOS. The Mac has its own New Task button in the window toolbar (`MacToolbar`), which opens
    /// the quick add panel with the screen's project, so nothing is added here.
    @ViewBuilder private func addControl(_ content: Content) -> some View {
        #if os(macOS)
        content
        #else
        content.criaFab(menu: fabMenu, isHidden: selection?.isActive == true) { sheet = .quickAdd }
        #endif
    }

    /// Press and hold on +: the same Ramble and photo sheets as Browse's Add menu, with Ramble only where the on-device
    /// model is offered.
    private var fabMenu: [FabMenuItem] {
        var items: [FabMenuItem] = []
        if aiStatus.isOfferable {
            items.append(FabMenuItem(title: "Ramble", systemImage: "waveform", isDisabled: aiStatus.notReadyMessage != nil) {
                sheet = .ramble
            })
        }
        items.append(FabMenuItem(title: "List from photo", systemImage: "camera") { sheet = .photo })
        // Undo once the toast has faded: the iPhone has no ⌘Z.
        if let undo, let message = undo.nextMessage {
            items.append(FabMenuItem(title: "Undo: \(message)", systemImage: "arrow.uturn.backward") { undo.undo() })
        }
        return items
    }

    /// Present the next sheet after the current one has gone, or SwiftUI drops the request.
    private func handOff(_ next: AddSheet) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            sheet = next
        }
    }
}

extension View {
    func quickAdd(services: AppServices, contextProjectId: String? = nil, dueToday: Bool = false) -> some View {
        modifier(QuickAddButton(services: services, contextProjectId: contextProjectId, dueToday: dueToday))
    }
}
