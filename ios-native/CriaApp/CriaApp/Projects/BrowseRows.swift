import CriaKit
import SwiftUI

/// A label waiting for delete confirmation, with how many tasks carry it.
struct LabelDeleteTarget {
    let label: LabelRecord
    let taskCount: Int

    var message: String {
        let name = "\u{201C}\(label.title)\u{201D}"
        switch taskCount {
        case 0: return "No tasks carry \(name). This cannot be undone."
        case 1: return "\(name) will be removed from 1 task. This cannot be undone."
        default: return "\(name) will be removed from \(taskCount) tasks. This cannot be undone."
        }
    }
}

struct FilterEditorTarget: Identifiable {
    let record: SavedFilterRecord?
    var id: Int { record?.serverId ?? 0 }
}

/// A project in the tree. The colour ring with its progress pie (or the project's custom icon, chosen on the Mac and
/// synced with the account) sits in the label's icon column, so a root project lines up with Inbox and Favourites;
/// children indent by depth only. The expand chevron sits at the trailing end.
struct ProjectRowView: View {
    let row: ProjectTreeRow
    let openCount: Int
    /// Design system v2: the share of tasks done, drawn as a pie inside a ring in place of the plain dot.
    var progress: Double?
    let onToggle: () -> Void
    @Environment(\.preferences) private var preferences

    var body: some View {
        HStack(spacing: 4) {
            NavigationLink(value: Route.project(row.project.localId)) {
                HStack(spacing: 8) {
                    Label {
                        Text(row.project.title).font(Theme.rowTitle)
                    } icon: {
                        projectIcon
                    }
                    if row.project.isFavorite {
                        Image(systemName: "star.fill").font(Theme.footnote).foregroundStyle(Color(.warning))
                    }
                    Spacer(minLength: 0)
                    if openCount > 0 {
                        Text("\(openCount)").font(Theme.rowTitle).foregroundStyle(Color(.mutedForeground))
                    }
                }
            }
            if row.hasChildren { toggle }
        }
        .padding(.leading, CGFloat(row.depth) * 22)
    }

    @ViewBuilder private var projectIcon: some View {
        let colour = Color(hexString: row.project.hexColor) ?? Color(.mutedForeground)
        if let symbol = preferences.custom.projectIcon(serverId: row.project.serverId, localId: row.project.localId) {
            Image(systemName: symbol).foregroundStyle(colour)
        } else {
            Circle()
                .strokeBorder(colour, lineWidth: 2)
                .overlay {
                    if let progress, progress > 0 { ProgressPieSlice(fraction: progress).fill(colour).padding(3) }
                }
                .frame(width: 14, height: 14)
                .accessibilityHidden(true)
        }
    }

    /// Beside the link, not inside it, so a tap here expands or collapses instead of opening the project.
    private var toggle: some View {
        Button(action: onToggle) {
            Image(systemName: "chevron.down")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(.mutedForeground))
                .rotationEffect(.degrees(row.isExpanded ? 180 : 0))
                .motion(.spring(duration: 0.24, bounce: 0.25), value: row.isExpanded)
                .frame(width: max(32, Theme.touchTarget), height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .macPointer()
        .accessibilityLabel(row.isExpanded ? "Collapse \(row.project.title)" : "Expand \(row.project.title)")
    }
}
