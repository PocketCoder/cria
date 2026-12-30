import CriaKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// What a project screen reads for its title, subtitle and view pills.
struct ProjectScreenData: Equatable, Sendable {
    var views: [ViewRecord] = []
    var project: ProjectRecord?
    var openCount = 0

    static func read(_ reading: CriaStore, projectLocalId: String) throws -> ProjectScreenData {
        try ProjectScreenData(
            views: reading.views(forProject: projectLocalId),
            project: reading.project(localId: projectLocalId),
            openCount: reading.openTaskCount(projectLocalId: projectLocalId)
        )
    }
}

/// The line under a project's large title (colour dot and open count, like Today's date line) and a scrolling row
/// of view pills. The last pill opens Manage views. A project with a background shows it as a banner on top.
struct ProjectHeader: View {
    let views: [ViewRecord]
    let selectedId: String?
    let colour: Color?
    let openCount: Int
    let canManage: Bool
    let onSelect: (String) -> Void
    let onManage: () -> Void
    /// Opens the project's info page. Nil hides the Info pill (a project with no page to show).
    var onInfo: (() -> Void)?
    /// The project's background, once loaded. Nil (no background, or not loaded yet) shows no banner.
    var background: PlatformImage?
    /// Holds the banner's height with a blank while an expected image decodes, so the content does not jump.
    var reservesBanner = false
    /// Shorter when pinned above a board or timeline, which need the height.
    var bannerHeight: CGFloat = 120
    #if os(macOS)
    /// The Mac's in-content header (`MacProjectHeader`) in place of the subtitle and pills; the view picker is in the
    /// toolbar there.
    var macTitle = ""
    var macProject: ProjectRecord?
    var macProjectLocalId = ""
    var macServices: AppServices?
    /// List view: shows the ⓘ toggle for the project info rail.
    var macShowsInfoToggle = false
    #endif

    /// One view and nothing to manage: a single pill would only repeat the title.
    private var showsPills: Bool { views.count > 1 || canManage || onInfo != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let background {
                ProjectBackgroundBanner(image: background, height: bannerHeight)
                    .transition(.opacity)
            } else if reservesBanner {
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
                    .frame(maxWidth: .infinity)
                    .frame(height: bannerHeight)
                    .accessibilityHidden(true)
            }
            #if os(macOS)
            MacProjectHeader(
                title: macTitle, colour: colour, subtitle: openCount == 1 ? "1 open task" : "\(openCount) open tasks",
                project: macProject, projectLocalId: macProjectLocalId, services: macServices,
                showsInfoToggle: macShowsInfoToggle, canManage: canManage, onManage: onManage
            )
            #else
            subtitle
            if showsPills { pills }
            #endif
        }
        .textCase(nil)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var subtitle: some View {
        HStack(spacing: 6) {
            if let colour {
                Circle().fill(colour).frame(width: 8, height: 8).accessibilityHidden(true)
            }
            Text("\(openCount) open")
        }
        .font(Theme.rowSubtitle)
        .foregroundStyle(Color(.mutedForeground))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(openCount == 1 ? "1 open task" : "\(openCount) open tasks")
    }

    private var pills: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(views, id: \.localId) { view in pill(view).id(view.localId) }
                    if canManage { managePill }
                    if let onInfo { infoPill(onInfo) }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onAppear { proxy.scrollTo(selectedId) }
            .onChange(of: selectedId) { _, id in withMotion { proxy.scrollTo(id) } }
        }
        .sensoryFeedback(.selection, trigger: selectedId)
    }

    private func pill(_ view: ViewRecord) -> some View {
        let selected = view.localId == selectedId
        return Button {
            onSelect(view.localId)
        } label: {
            Label(ViewManagement.label(view.slot), systemImage: Self.icon(view.viewKind))
                .modifier(PillStyle(selected: selected))
        }
        .buttonStyle(.plain)
        .macPointer()
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var managePill: some View {
        Button(action: onManage) {
            Label("Manage", systemImage: "slider.horizontal.3")
                .modifier(PillStyle(selected: false))
        }
        .buttonStyle(.plain)
        .macPointer()
        .accessibilityLabel("Manage views")
    }

    private func infoPill(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label("Info", systemImage: "info.circle")
                .modifier(PillStyle(selected: false))
        }
        .buttonStyle(.plain)
        .macPointer()
        .accessibilityLabel("Project info")
    }

    static func icon(_ kind: ViewKind) -> String {
        switch kind {
        case .list: return "list.bullet"
        case .kanban: return "rectangle.split.3x1"
        case .table: return "tablecells"
        case .gantt: return "chart.bar.doc.horizontal"
        }
    }
}

/// Selected pills are filled with the accent; the others sit on the cell colour.
private struct PillStyle: ViewModifier {
    let selected: Bool
    @ScaledMetric(relativeTo: .subheadline) private var height: CGFloat = 36

    func body(content: Content) -> some View {
        content
            .font(Theme.rowSubtitle.weight(.medium))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(minHeight: height)
            .foregroundStyle(selected ? Color(.primaryForeground) : Color(.foreground))
            .background(selected ? Color(.primary) : Color(.cell), in: Capsule())
            .contentShape(Capsule())
    }
}

/// The header pinned above a view that is not a list (board, timeline, wide table).
struct PinnedProjectHeader<Content: View>: View {
    let header: ProjectHeader
    @ViewBuilder let content: Content

    private var compactHeader: ProjectHeader {
        var compact = header
        compact.bannerHeight = 72
        return compact
    }

    var body: some View {
        VStack(spacing: 0) {
            compactHeader
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 12)
            content
        }
        .background(Theme.canvas)
    }
}
