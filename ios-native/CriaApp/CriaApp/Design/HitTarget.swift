import SwiftUI

extension View {
    /// Widens a small icon's tap area to 44pt on iOS (the Mac's pointer keeps the drawn size). Goes on the button's
    /// label. With `keepsLayout` the extra area overhangs its neighbours, so the row does not grow.
    @ViewBuilder
    func criaHitTarget(drawn: CGFloat = 0, keepsLayout: Bool = false) -> some View {
        #if os(iOS)
        let overhang = keepsLayout ? max(0, (Theme.touchTarget - drawn) / 2) : 0
        frame(minWidth: Theme.touchTarget, minHeight: Theme.touchTarget)
            .contentShape(Rectangle())
            .padding(-overhang)
        #else
        contentShape(Rectangle())
        #endif
    }
}

extension PriorityCheck {
    /// The ring at a text size: it grows with Dynamic Type, up to 1.6 times.
    static func ring(_ size: CGFloat, _ typeScale: CGFloat) -> CGFloat { size * min(max(typeScale, 1), 1.6) }

    /// The ring's tap area, keeping the same space round a ring that has grown.
    static func target(_ ring: CGFloat) -> CGFloat { max(Theme.checkTarget, ring + Theme.checkTarget - Theme.checkSize) }
}
