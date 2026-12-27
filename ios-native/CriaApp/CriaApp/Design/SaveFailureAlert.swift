import SwiftUI

extension View {
    /// The "Could not save" alert for a user action the store refused (a task in an archived project, say). Set
    /// `failure` to `ErrorMessage.text(for:)`; closing the alert clears it.
    func saveFailureAlert(_ failure: Binding<String?>) -> some View {
        errorHaptic(failure.wrappedValue)
            .alert(
                "Could not save",
                isPresented: Binding(get: { failure.wrappedValue != nil }, set: { if !$0 { failure.wrappedValue = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(failure.wrappedValue ?? "")
            }
    }
}
