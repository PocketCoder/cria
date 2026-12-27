import SwiftUI

extension View {
    /// Shows `text` in a small capsule at the bottom for a moment, then clears it ("Link copied").
    func transientNotice(_ text: Binding<String?>) -> some View {
        modifier(TransientNotice(text: text))
    }
}

private struct TransientNotice: ViewModifier {
    @Binding var text: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let text {
                    Label(text, systemImage: "checkmark.circle.fill")
                        .font(.subheadline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .floatingGlass()
                        .padding(.bottom, 24)
                        .transition(reduceMotion ? AnyTransition.opacity : .move(edge: .bottom).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .animation(.snappy, value: text)
            .task(id: text) {
                guard text != nil else { return }
                try? await Task.sleep(for: .seconds(1.6))
                if !Task.isCancelled { text = nil }
            }
    }
}
