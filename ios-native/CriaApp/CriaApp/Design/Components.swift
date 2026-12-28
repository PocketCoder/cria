import CriaKit
import SwiftUI

/// Small tinted capsule for due date, project and labels: at least 22pt high (growing with Dynamic Type), 12pt
/// medium, 13% fill. The icon and dot are decorative; VoiceOver reads the text.
struct CriaChip: View {
    let text: String
    var systemImage: String?
    var dot: Color?
    var tint: Color = Color(.mutedForeground)
    var filled = false
    var showsChevron = false // The chip opens a menu to choose from.
    @ScaledMetric(relativeTo: .caption) private var minHeight = Theme.chipHeight
    @ScaledMetric(relativeTo: .subheadline) private var largeMinHeight = Theme.largeChipHeight
    @Environment(\.criaChipSize) private var size
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(spacing: isLarge ? 5 : 4) {
            if let dot { Circle().fill(dot).frame(width: 7, height: 7).accessibilityHidden(true) }
            if let systemImage { Image(systemName: systemImage).imageScale(.small).accessibilityHidden(true) }
            // Empty text is an icon-only chip .
            if !text.isEmpty { Text(text).lineLimit(1).foregroundStyle(textColour) }
            if showsChevron { Image(systemName: "chevron.down").font(.caption2.weight(.semibold)).accessibilityHidden(true) }
        }
        .font(isLarge ? Theme.largeChip : Theme.chip)
        .padding(.horizontal, isLarge ? 12 : 8)
        .padding(.vertical, isLarge ? 4 : 2)
        .frame(minHeight: isLarge ? largeMinHeight : minHeight)
        .foregroundStyle(filled ? Color(.primaryForeground) : tint)
        .background(filled ? tint : tint.opacity(0.13), in: Capsule())
        .accessibilityElement(children: .combine)
    }

    private var isLarge: Bool { size == .large }

    /// The tint, unless it is too faint to read on its own 13% fill (a pale label colour, or a mid tone in light
    /// mode): then the text falls back to the foreground and only the icon, dot and fill carry the colour.
    private var textColour: Color {
        guard !filled else { return Color(.primaryForeground) }
        let needed = contrast == .increased ? 7.0 : 4.5
        return ChipContrast.readable(tint, scheme: colorScheme, needed: needed) ? tint : Color(.foreground)
    }
}

/// WCAG contrast for chip text drawn in a colour over a 13% wash of that colour on a cell.
enum ChipContrast {
    private struct ReadableKey: Hashable {
        let tint: Color
        let isDark: Bool
        let needed: Double
    }

    /// Answers per tint and appearance, so chips do not resolve two dynamic colours and redo the luminance maths on
    /// every row pass. The set of tints is small (tokens and label colours); the bound only guards against a leak.
    @MainActor private static var readableCache: [ReadableKey: Bool] = [:]

    /// Whether text in `tint` reaches `needed` contrast over its own wash on a cell.
    @MainActor
    static func readable(_ tint: Color, scheme: ColorScheme, needed: Double) -> Bool {
        let key = ReadableKey(tint: tint, isDark: scheme == .dark, needed: needed)
        if let known = readableCache[key] { return known }
        var environment = EnvironmentValues()
        environment.colorScheme = scheme
        let result = ratio(tint.resolve(in: environment), over: Color(.cell).resolve(in: environment)) >= needed
        if readableCache.count > 512 { readableCache.removeAll() }
        readableCache[key] = result
        return result
    }

    static func ratio(_ tint: Color.Resolved, over base: Color.Resolved) -> Double {
        let wash = 0.13
        let background = [
            Double(base.red) * (1 - wash) + Double(tint.red) * wash,
            Double(base.green) * (1 - wash) + Double(tint.green) * wash,
            Double(base.blue) * (1 - wash) + Double(tint.blue) * wash
        ]
        let first = luminance([Double(tint.red), Double(tint.green), Double(tint.blue)])
        let second = luminance(background)
        return (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    /// Relative luminance from gamma-encoded sRGB components.
    private static func luminance(_ rgb: [Double]) -> Double {
        let linear = rgb.map { value in
            let clamped = min(max(value, 0), 1)
            return clamped <= 0.04045 ? clamped / 12.92 : pow((clamped + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
}

/// Completion ring: priority-coloured stroke and soft fill. Completing pops the circle, draws the tick and plays a
/// success haptic; design system v2 dropped the ring burst and sparks, so completion stays quiet. Reduce Motion skips
/// the pop and fades the tick in; the haptic stays. The ring grows a little with Dynamic Type.
struct PriorityCheck: View {
    let priority: Int
    let isDone: Bool
    var size: CGFloat = Theme.checkSize
    /// Returns false when the change was refused, so the haptic, sound and pop do not claim it worked.
    let action: () -> Bool
    @State private var burst = 0
    /// Every completion, burst or not, so the haptic plays under Reduce Motion too.
    @State private var completions = 0
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.playsCompletionSound) private var playsSound
    @Environment(\.preferences) private var preferences

    private var color: Color { ThemeToken.priority(priority).map { Color($0) } ?? Color(.mutedForeground) }

    /// The tick on a filled ring: dark on the priority colours, where white fell under 3:1 (1.9 on High in dark mode).
    static func tick(_ priority: Int) -> Color {
        ThemeToken.priority(priority) == nil ? Color(.primaryForeground) : Color(.priorityForeground)
    }

    private var ring: CGFloat { size * min(max(typeScale, 1), 1.6) }

    var body: some View {
        #if os(macOS)
        MacPriorityRing(priority: priority, isDone: isDone, size: size, action: action)
        #else
        iosBody
        #endif
    }

    private var iosBody: some View {
        Button {
            guard action(), !isDone else { return }
            completions += 1
            if !reduceMotion { burst += 1 }
            if playsSound { CompletionSound.play(preferences.custom.completionTone) }
        } label: {
            ZStack {
                Circle().fill(isDone ? color : color.opacity(priority > 0 ? 0.16 : 0))
                Circle().strokeBorder(color, lineWidth: 2)
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: ring * 0.5, weight: .heavy))
                        .foregroundStyle(Self.tick(priority))
                        .transition(reduceMotion ? AnyTransition.opacity : AnyTransition.scale.combined(with: .opacity))
                }
            }
            .frame(width: ring, height: ring)
            .keyframeAnimator(initialValue: 1.0, trigger: burst) { view, scale in
                view.scaleEffect(scale)
            } keyframes: { _ in
                SpringKeyframe(1.28, duration: 0.13)
                SpringKeyframe(0.92, duration: 0.11)
                SpringKeyframe(1.0, duration: 0.12)
            }
            .frame(width: max(Theme.checkTarget, ring), height: max(Theme.checkTarget, ring))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
        .sensoryFeedback(.success, trigger: completions)
        .animation(reduceMotion ? .easeInOut(duration: 0.15) : .spring(duration: 0.28), value: isDone)
        .accessibilityLabel(isDone ? "Mark not done" : "Complete")
        .accessibilityValue(priorityName)
    }

    /// "High priority", read after the action so VoiceOver users hear what the ring colour shows.
    private var priorityName: String {
        guard priority > 0, TableCells.priorityNames.indices.contains(priority) else { return "" }
        return "\(TableCells.priorityNames[priority]) priority"
    }
}

/// A shortcut offered when the floating add button is pressed and held.
struct FabMenuItem {
    let title: String
    let systemImage: String
    var isDisabled = false
    let action: () -> Void
}

/// Floating add button: solid primary circle (glass is reserved for bars and toolbar buttons). With menu items, a tap
/// still adds a task and a press and hold offers the items.
struct CriaFab: View {
    /// Height the button covers above the bottom safe area: 60pt circle plus 16pt padding, and a little air.
    static let clearance: CGFloat = 84

    let action: () -> Void
    var menuItems: [FabMenuItem] = []

    var body: some View {
        Group {
            if menuItems.isEmpty {
                Button(action: action) { face }
                    .buttonStyle(.plain)
                    .macPointer()
            } else {
                Menu {
                    ForEach(menuItems.indices, id: \.self) { index in
                        let item = menuItems[index]
                        Button(item.title, systemImage: item.systemImage, action: item.action)
                            .disabled(item.isDisabled)
                    }
                } label: {
                    face
                } primaryAction: {
                    action()
                }
                .menuStyle(.button)
                .macPointer()
                .buttonStyle(.plain)
                .macPointer()
                .accessibilityHint("Touch and hold for more ways to add")
                .accessibilityActions {
                    // The press-and-hold shortcuts, reachable from the VoiceOver actions rotor.
                    ForEach(menuItems.indices.filter { !menuItems[$0].isDisabled }, id: \.self) { index in
                        Button(menuItems[index].title, action: menuItems[index].action)
                    }
                }
            }
        }
        .accessibilityLabel("Add task")
        .accessibilityShowsLargeContentViewer {
            Label("Add task", systemImage: "plus")
        }
        .accessibilityIdentifier("fab.add")
        .padding(.trailing, 21)
        .padding(.bottom, 16)
    }

    /// Fixed size, like a tab bar button: the large content viewer stands in for Dynamic Type. Design system v2: on
    /// iOS 26 the plus is floating chrome, so it is Liquid Glass tinted Llama purple, its own control apart from the
    /// glass tab bar, with no drop shadow of its own. Earlier versions keep the filled circle.
    @ViewBuilder private var face: some View {
        let glyph = Image(systemName: "plus")
            .font(.system(size: 24, weight: .semibold))
            .frame(width: 60, height: 60)
            .foregroundStyle(Color(.primaryForeground))
        #if os(iOS)
        if #available(iOS 26, *) {
            glyph.glassEffect(.regular.tint(Color(.primary)).interactive(), in: .circle)
        } else {
            glyph.background(Color(.primary), in: Circle())
                .shadow(color: Color(.primary).opacity(0.4), radius: 12, y: 6)
        }
        #else
        glyph.background(Color(.primary), in: Circle())
        #endif
    }
}

/// Prominent capsule: filled primary with a bouncy press.
struct CriaPrimaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headline)
            .padding(.horizontal, 20)
            .frame(minHeight: 50)
            .foregroundStyle(Color(.primaryForeground))
            .background(Color(.primary), in: Capsule())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.8 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

struct CriaSecondaryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headline)
            .padding(.horizontal, 20)
            .frame(minHeight: 50)
            .foregroundStyle(Color(.primary))
            .background(Color(.primarySoft), in: Capsule())
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(configuration.isPressed && reduceMotion ? 0.8 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.4), value: configuration.isPressed)
    }
}

/// A button with no box of its own, for rows in lists and forms: the Mac draws a grey rounded box behind each one,
/// inside the row's own card. Text is primary (destructive for a destructive role) unless the label sets its own
/// colour, a pointer over it shows the web rows' 5% wash, and the whole row stays clickable.
struct FormRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        FormRowButtonBody(configuration: configuration)
    }
}

private struct FormRowButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    var body: some View {
        configuration.label
            .foregroundStyle(configuration.role == .destructive ? Color(.destructive) : Color(.primary))
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                    .fill(Color(.foreground).opacity(hovering && isEnabled ? 0.05 : 0))
                    .padding(.horizontal, -6)
                    .padding(.vertical, -3)
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.4)
            .onHover { hovering = $0 }
    }
}

extension View {
    /// Warm grouped background behind a `List` or `Form`, rows on the cell colour. Corner radius, separators,
    /// swipe, edit mode and the scroll-edge effect stay system-drawn.
    func criaSurface() -> some View {
        #if os(macOS)
        // The system's grouped look: a second background per row reads as a box inside a box. Row buttons lose the
        // grey bezel the Mac gives a default button in a list; applied inside a sheet's toolbar, so Cancel and Save
        // keep the system style.
        // Forms take the grouped cards rather than the Mac's default two-column layout.
        buttonStyle(FormRowButtonStyle())
            .formStyle(.grouped)
        #else
        scrollContentBackground(.hidden)
            .background(Color(.grouped))
            .listRowBackground(Color(.cell))
        #endif
    }

    /// A list of tasks (design system v2): on iOS the rows sit straight on the warm canvas, with no grouped cards and
    /// no separators between rows; section headings (`CriaSectionHeading`) carry the only hairlines. Swipe, edit mode
    /// and the scroll-edge effect stay system-drawn. Settings and form sheets keep `criaSurface()`. The Mac's task
    /// lists already sit on the window canvas, so it is `criaSurface()` there.
    func criaTaskList() -> some View {
        #if os(macOS)
        criaSurface()
            .modifier(CloseInlineCardOnOutsideTap())
        #else
        listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color(.background))
            // Row backgrounds and separators are set per row, so the rows read this (`criaTaskListRow()`); set on
            // the list itself they are ignored and plain rows draw the system's black.
            .environment(\.onTaskCanvas, true)
            // A tap anywhere outside the open task card closes it.
            .modifier(CloseInlineCardOnOutsideTap())
        #endif
    }

    /// A row of a `criaTaskList()`: the canvas behind it and no separator. Elsewhere (a form's cells) it is unchanged.
    func criaTaskListRow() -> some View {
        modifier(TaskCanvasRow())
    }

    /// FAB pinned bottom-trailing, above the tab bar. For list screens only (not Search or task detail). The extra
    /// bottom margin lets the last row scroll clear of the button.
    func criaFab(menu: [FabMenuItem] = [], isHidden: Bool = false, _ action: @escaping () -> Void) -> some View {
        contentMargins(.bottom, isHidden ? 0 : CriaFab.clearance, for: .scrollContent)
            .overlay(alignment: .bottomTrailing) {
                if !isHidden { CriaFab(action: action, menuItems: menu).transition(.opacity) }
            }
    }

    /// Prominent button: Liquid Glass on iOS 26, filled primary capsule before.
    @ViewBuilder
    func criaProminent() -> some View {
        if #available(iOS 26, macOS 26, *) {
            buttonStyle(.glassProminent).controlSize(.large)
        } else {
            buttonStyle(CriaPrimaryButtonStyle())
        }
    }
}

/// Confirm button in a sheet toolbar: glass prominent on iOS 26, bordered prominent before.
struct CriaProminentToolbarButton: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, macOS 26, *) {
            content.buttonStyle(.glassProminent)
        } else {
            content.buttonStyle(.borderedProminent)
        }
    }
}

/// How big a `CriaChip` draws. Rows keep `.regular`; a chip row that is the main control, such as quick add's on iOS,
/// sets `.large` so its text is readable and its targets are easier to tap.
enum CriaChipSize {
    case regular, large
}

private struct CriaChipSizeKey: EnvironmentKey {
    static let defaultValue = CriaChipSize.regular
}

extension EnvironmentValues {
    var criaChipSize: CriaChipSize {
        get { self[CriaChipSizeKey.self] }
        set { self[CriaChipSizeKey.self] = newValue }
    }
}
