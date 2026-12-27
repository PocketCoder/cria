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
