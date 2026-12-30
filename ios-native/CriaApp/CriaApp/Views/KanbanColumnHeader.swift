import CriaKit
import SwiftUI

// MARK: Header

extension KanbanColumnView {
    var header: some View {
        HStack(spacing: 6) {
            collapseButton
            // Title, count and role badges read as one heading, e.g. "To do, 3 of 5 tasks, full, Done column".
            HStack(spacing: 6) {
                Text(column.bucket.title)
                    .font(Self.titleFont)
                    .foregroundStyle(Color(.foreground))
                    .lineLimit(2)
                Text(column.atLimit ? "\(countText) \u{00B7} full" : countText)
                    .font(Theme.caption)
                    .monospacedDigit()
                    .foregroundStyle(column.atLimit ? Color(.destructive) : Self.countColour)
                    .accessibilityLabel(spokenCount)
                roleBadge
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 4)
            if !readOnly { columnMenu }
        }
        .padding(.leading, 4)
        .frame(minHeight: Self.headerHeight)
    }

    /// Folds the column into a strip (remembered for this view on this device).
    var collapseButton: some View {
        Button(action: onToggleCollapse) {
            Image(systemName: "chevron.down")
                .font(Theme.caption.weight(.semibold))
                .foregroundStyle(Color(.mutedForeground))
                .frame(width: 24, height: Self.headerHeight)
                .kanbanHeaderTarget(width: 24, height: Self.headerHeight)
        }
        .buttonStyle(.plain)
        .macPointer()
        .accessibilityLabel("Collapse \(column.bucket.title)")
    }

    #if os(macOS)
    private static let menuWidth: CGFloat = 24
    #else
    private static let menuWidth: CGFloat = 36
    #endif

    var columnMenu: some View {
        let roles = Kanban.roles(of: column.bucket, in: view)
        return Menu {
            #if os(macOS)
            macColumnMenu(isDone: roles.isDone)
            #else
            Button("Edit column", systemImage: "pencil") { onEdit() }
            // The roles are stored by server id, so a column that has not synced yet cannot take one.
            if column.bucket.serverId != nil {
                Button(roles.isDone ? "Stop using as done column" : "Set as done column", systemImage: "checkmark.circle") {
                    onSetRole(.done)
                }
                Button(roles.isDefault ? "Stop using as default column" : "Set as default column", systemImage: "tray.and.arrow.down") {
                    onSetRole(.defaultColumn)
                }
            }
            #endif
        } label: {
            Image(systemName: "ellipsis")
                .font(Theme.rowSubtitle.weight(.semibold))
                .foregroundStyle(Color(.mutedForeground))
                .frame(width: Self.menuWidth, height: Self.headerHeight)
                .kanbanHeaderTarget(width: Self.menuWidth, height: Self.headerHeight)
        }
        // No bezel or chevron on the Mac: a plain icon like the rest of the header.
        .macChipMenu()
        .accessibilityLabel("Options for \(column.bucket.title)")
    }

    @ViewBuilder var roleBadge: some View {
        let roles = Kanban.roles(of: column.bucket, in: view)
        if roles.isDone {
            Image(systemName: "checkmark.circle.fill")
                .font(Theme.caption)
                .foregroundStyle(Color(.success))
                .accessibilityLabel("Done column")
        }
        if roles.isDefault {
            // New tasks land here. Not a flag, which only means a deadline.
            Image(systemName: "tray.and.arrow.down.fill")
                .font(Theme.caption)
                .foregroundStyle(Color(.primary))
                .accessibilityLabel("Default column")
        }
    }

    var spokenCount: String {
        let count = column.tasks.count
        guard column.bucket.limit > 0 else { return SpokenText.tasks(count) }
        return "\(count) of \(column.bucket.limit) tasks" + (column.atLimit ? ", full" : "")
    }

    var countText: String {
        column.bucket.limit > 0 ? "\(column.tasks.count)/\(column.bucket.limit)" : "\(column.tasks.count)"
    }
}

private extension View {
    /// A 44pt tap area on iOS around a smaller icon, without making the header taller or moving its title.
    func kanbanHeaderTarget(width: CGFloat, height: CGFloat) -> some View {
        let wide = max(0, (Theme.touchTarget - width) / 2)
        let tall = max(0, (Theme.touchTarget - height) / 2)
        return padding(.horizontal, wide)
            .padding(.vertical, tall)
            .contentShape(Rectangle())
            .padding(.horizontal, -wide)
            .padding(.vertical, -tall)
    }
}
