import SwiftUI

/// Design system v2's ProgressPie: a pie slice from twelve o'clock, clockwise, for `fraction` (0 to 1) of the circle.
struct ProgressPieSlice: Shape {
    var fraction: Double

    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let clamped = min(max(fraction, 0), 1)
        var path = Path()
        guard clamped > 0 else { return path }
        if clamped >= 1 { return Path(ellipseIn: rect) }
        path.move(to: centre)
        path.addArc(
            center: centre, radius: radius, startAngle: .degrees(-90),
            endAngle: .degrees(-90 + 360 * clamped), clockwise: false
        )
        path.closeSubpath()
        return path
    }
}
