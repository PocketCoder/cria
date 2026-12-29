import SwiftUI

/// A Settings row that opens a sub-screen in a sheet with Done, in place of pushing it (`SettingsLinkRow` uses it on the
/// Mac). The window's sidebar is its navigation: a push beside it would bring a second way back.
struct MacSettingsSheetLink<Label: View, Destination: View>: View {
    let destination: () -> Destination
    let label: () -> Label
    @State private var isPresented = false

    init(@ViewBuilder destination: @escaping () -> Destination, @ViewBuilder label: @escaping () -> Label) {
        self.destination = destination
        self.label = label
    }

    var body: some View {
        trigger.sheet(isPresented: $isPresented) {
            NavigationStack {
                destination()
                    .formStyle(.grouped)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { isPresented = false }
                        }
                    }
            }
            .frame(minWidth: 520, idealWidth: 560, minHeight: 440, idealHeight: 520)
        }
    }

    private var trigger: some View {
        Button { isPresented = true } label: {
            HStack {
                label()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(MacTheme.label3)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .macPointer()
    }
}
