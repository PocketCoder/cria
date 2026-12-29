import CriaKit
import SwiftUI

/// Settings > Appearance: the theme (read by `RootView`) and the completion sound (read by `PriorityCheck`). Both follow
/// the account (`PreferencesModel` pushes them).
struct AppearanceSections: View {
    @Bindable var prefs: PreferencesModel

    var body: some View {
        Section {
            LabeledContent("Theme") {
                Picker("Theme", selection: $prefs.value.colorScheme) {
                    ForEach(ColorSchemePreference.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
        }
        Section {
            Toggle("Play a sound", isOn: $prefs.value.playSoundWhenDone)
            if prefs.value.playSoundWhenDone {
                Picker("Tone", selection: $prefs.value.custom.completionTone) {
                    ForEach(CompletionTone.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                // Play the choice, so it can be heard before leaving.
                .onChange(of: prefs.value.custom.completionTone) { _, tone in CompletionSound.play(tone) }
            }
        } header: {
            Text("Completing a task")
        } footer: {
            Text("Theme and sound follow your account to your other devices.")
        }
    }
}

extension ColorSchemePreference {
    var title: String {
        switch self {
        case .system: return "Auto"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}
