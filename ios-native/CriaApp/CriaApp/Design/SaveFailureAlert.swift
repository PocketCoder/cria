import SwiftUI

extension View {
    /// Says why a change was not saved, with the error haptic. `failure` holds the text from `ErrorMessage`.
    func saveFailureAlert(_ failure: Binding<String?>) -> some View {
        errorHaptic(failure.wrappedValue)
            .alert("Could not save", isPresented: Binding(
                get: { failure.wrappedValue != nil }, set: { if !$0 { failure.wrappedValue = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(failure.wrappedValue ?? "")
            }
    }
}
