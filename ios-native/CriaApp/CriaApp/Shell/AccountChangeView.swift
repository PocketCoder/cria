import CriaKit
import SwiftUI

/// Shown after signing in when this device still holds changes another account never sent. Queued changes name tasks by
/// the old server's numbers, so sending them from here could edit or delete the wrong ones.
struct AccountChangeView: View {
    let model: AppModel
    let change: AccountChange
    @State private var confirmsDelete = false

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2.badge.gearshape")
                .font(.largeTitle)
                .foregroundStyle(Color(.mutedForeground))
            Text("Unsent changes on this device")
                .font(.headline)
            Text(message)
                .multilineTextAlignment(.center)
            VStack(spacing: 12) {
                if !change.ownerKnown {
                    Button("They are mine, send them") { Task { await model.resolveAccountChange(keepChanges: true) } }
                        .buttonStyle(.borderedProminent)
                }
                Button("Sign out and keep them") { Task { await model.signOut() } }
                    .buttonStyle(.bordered)
                Button("Delete them", role: .destructive) { confirmsDelete = true }
            }
        }
        .padding(24)
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .alert("Delete the unsent changes?", isPresented: $confirmsDelete) {
            Button("Delete", role: .destructive) { Task { await model.resolveAccountChange(keepChanges: false) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They were never sent to a server, so they cannot be recovered.")
        }
    }

    private var message: String {
        let count = change.unsent == 1 ? "1 change" : "\(change.unsent) changes"
        let place = change.server.map { " on \($0)" } ?? ""
        if change.ownerKnown {
            return "This device has \(count) made with another account\(place) and never sent. "
                + "To send them, sign out and sign in to that account again."
        }
        return "This device has \(count)\(place) never sent, and Cria cannot tell which account made them."
    }
}
