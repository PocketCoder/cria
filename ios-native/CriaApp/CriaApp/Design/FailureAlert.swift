import SwiftUI

extension View {
    /// The alert for something that failed: shows while `message` has text, and OK clears it. The text comes from
    /// `ErrorMessage.text(for:)`.
    func failureAlert(_ title: String = "Could not save", message: Binding<String?>) -> some View {
        alert(title, isPresented: Binding(
            get: { message.wrappedValue != nil },
            set: { if !$0 { message.wrappedValue = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message.wrappedValue ?? "")
        }
    }
}
