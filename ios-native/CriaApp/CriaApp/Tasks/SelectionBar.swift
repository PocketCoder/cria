import CriaKit
import SwiftUI

/// What the bulk action buttons do, for the iOS toolbar and the Mac bar alike.
struct SelectionActions {
    let onComplete: () -> Void
    let onDeadline: () -> Void
    let onDefer: (DeferPreset) -> Void
    let onMove: () -> Void
    let onPriority: (Int) -> Void
    let onDelete: () -> Void
}

/// The choices in the Defer menu.
private struct DeferChoices: View {
    let onDefer: (DeferPreset) -> Void

    var body: some View {
        ForEach(DeferPreset.allCases, id: \.self) { preset in
            Button(preset.title) { onDefer(preset) }
        }
    }
}

/// The choices in the Priority menu, highest first.
private struct PriorityChoices: View {
    let onPriority: (Int) -> Void

    var body: some View {
        ForEach([5, 4, 3, 2, 1, 0], id: \.self) { priority in
            Button(priority == 0 ? "No priority" : TableCells.priorityNames[priority]) { onPriority(priority) }
        }
    }
}

#if os(iOS)
/// The bulk actions while selecting, as the system's bottom toolbar (glass on iOS 26), with the count in the title.
/// Icon buttons: the system gives them VoiceOver names and the large content viewer at accessibility text sizes.
struct SelectionToolbar: ToolbarContent {
    let count: Int
    let actions: SelectionActions

    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Text(count == 0 ? "Select tasks" : "\(count) selected").font(Theme.headline)
        }
        if #available(iOS 26, *) {
            ToolbarItemGroup(placement: .bottomBar) {
                complete
                deadline
                deferMenu
                move
                priorityMenu
            }
            ToolbarSpacer(.flexible, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) { delete }
        } else {
            ToolbarItemGroup(placement: .bottomBar) {
                complete
                Spacer()
                deadline
                Spacer()
                deferMenu
                Spacer()
                move
                Spacer()
                priorityMenu
                Spacer()
                delete
            }
        }
    }

    private var complete: some View {
        Button("Complete", systemImage: "checkmark.circle", action: actions.onComplete).disabled(count == 0)
    }

    private var deadline: some View {
        Button("Due date", systemImage: TaskSymbol.due, action: actions.onDeadline).disabled(count == 0)
    }

    private var deferMenu: some View {
        Menu("Defer", systemImage: "clock.arrow.circlepath") { DeferChoices(onDefer: actions.onDefer) }.disabled(count == 0)
    }

    private var move: some View {
        Button("Move", systemImage: "folder", action: actions.onMove).disabled(count == 0)
    }

    private var priorityMenu: some View {
        Menu("Priority", systemImage: TaskSymbol.priority) { PriorityChoices(onPriority: actions.onPriority) }.disabled(count == 0)
    }

    private var delete: some View {
        Button("Delete", systemImage: "trash", role: .destructive, action: actions.onDelete)
            .tint(Color(.destructive))
            .disabled(count == 0)
    }
}
#else
/// The Mac's bulk action bar, shown under the list while selecting.
struct SelectionBar: View {
    let count: Int
    let actions: SelectionActions

    var body: some View {
        VStack(spacing: 0) {
            Text(count == 0 ? "Select tasks" : "\(count) selected")
                .font(Theme.footnote.weight(.medium))
                .foregroundStyle(Color(.mutedForeground))
                .padding(.top, 6)
            buttons
        }
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    private var buttons: some View {
        HStack(spacing: 0) {
            Button(action: actions.onComplete) { barLabel("Complete", "checkmark.circle") }
            Button(action: actions.onDeadline) { barLabel("Due", TaskSymbol.due) }
            Menu { DeferChoices(onDefer: actions.onDefer) } label: { barLabel("Defer", "clock.arrow.circlepath") }
            Button(action: actions.onMove) { barLabel("Move", "folder") }
            Menu { PriorityChoices(onPriority: actions.onPriority) } label: { barLabel("Priority", TaskSymbol.priority) }
            Button(role: .destructive, action: actions.onDelete) { barLabel("Delete", "trash") }
                .tint(Color(.destructive))
        }
        .buttonStyle(.plain)
        .macPointer()
        .foregroundStyle(Color(.foreground))
        .disabled(count == 0)
        .padding(.bottom, 2)
    }

    private func barLabel(_ title: String, _ systemImage: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: systemImage).font(.title3)
            Text(title).font(Theme.footnote)
        }
        .frame(maxWidth: .infinity, minHeight: 48)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
#endif

/// A project to move the selected tasks to.
struct BulkMoveSheet: View {
    let services: AppServices
    let onPick: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var projects: [ProjectRecord] = []

    var body: some View { sheetContent.macSheetFrame() }

    @ViewBuilder private var sheetContent: some View {
        NavigationStack {
            List(projects, id: \.localId) { project in
                Button {
                    onPick(project.localId)
                    dismiss()
                } label: {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(Color(hexString: project.hexColor) ?? Color(.mutedForeground))
                            .frame(width: 10, height: 10)
                            .accessibilityHidden(true)
                        Text(project.title).foregroundStyle(Color(.foreground))
                    }
                }
            }
            .criaSurface()
            .navigationTitle("Move to")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel", systemImage: "xmark") { dismiss() } }
            }
            .task { projects = ProjectTree.visible((try? services.store.projects()) ?? []) }
        }
        .presentationDetents([.medium, .large])
    }
}
