import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Runs `body` with an animation, or without one while the system's Reduce Motion setting is on. For changes that move,
/// resize or scroll something; a plain fade can use `withAnimation`.
@MainActor
func withMotion<Result>(_ animation: Animation = .default, _ body: () throws -> Result) rethrows -> Result {
    try withAnimation(Motion.isReduced ? nil : animation, body)
}

@MainActor
enum Motion {
    static var isReduced: Bool {
        #if canImport(UIKit)
        UIAccessibility.isReduceMotionEnabled
        #else
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #endif
    }
}

extension View {
    /// `animation(_:value:)` that does nothing while Reduce Motion is on.
    func motion<Value: Equatable>(_ animation: Animation, value: Value) -> some View {
        modifier(MotionModifier(animation: animation, value: value))
    }

    /// Slides in from the bottom and fades; only fades while Reduce Motion is on.
    func slideTransition() -> some View { modifier(SlideTransition()) }
}

private struct MotionModifier<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

private struct SlideTransition: ViewModifier {
    func body(content: Content) -> some View {
        content.transition(Motion.isReduced ? AnyTransition.opacity : AnyTransition.move(edge: .bottom).combined(with: .opacity))
    }
}
