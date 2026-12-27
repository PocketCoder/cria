import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// `withAnimation` that honours Reduce Motion: the change happens at once instead of moving. For anything that slides,
/// grows or scrolls; plain fades can stay with `withAnimation`.
@MainActor
func withMotion<Result>(_ animation: Animation = .default, _ body: () throws -> Result) rethrows -> Result {
    #if canImport(UIKit)
    let reduced = UIAccessibility.isReduceMotionEnabled
    #else
    let reduced = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    #endif
    return try withAnimation(reduced ? nil : animation, body)
}

extension View {
    /// `animation(_:value:)` that honours Reduce Motion, as `withMotion` does.
    func motion(_ animation: Animation, value: some Equatable) -> some View {
        modifier(MotionModifier(animation: animation, value: value))
    }
}

private struct MotionModifier<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}
