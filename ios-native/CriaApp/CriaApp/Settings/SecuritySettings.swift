import CriaKit
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Settings > Security: password, email, two-factor authentication and the devices signed in.
struct SecuritySections: View {
    let services: AppServices
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    /// Nil until the server has answered.
    @State private var twoFactorOn: Bool?

    var body: some View {
        Section {
            SettingsLinkRow("Password") { ChangePasswordView(services: services, onSignOut: onSignOut) }
            SettingsLinkRow("Email address") { ChangeEmailView(services: services) }
            SettingsLinkRow("Two-factor authentication", value: twoFactorOn.map { $0 ? "On" : "Off" } ?? "") {
                TwoFactorView(services: services, isOn: $twoFactorOn, onSignOut: onSignOut)
            }
            SettingsLinkRow("Sessions") { SessionsView(services: services, onSignOut: onSignOut) }
        } footer: {
            Text("Sessions lists every device signed in to your account.")
        }
        .task {
            // No answer is not "Off": the value stays blank.
            if let status = try? await services.api.totpStatus() { twoFactorOn = status.enabled }
        }
    }
}

private struct TwoFactorView: View {
    let services: AppServices
    @Binding var isOn: Bool?
    let onSignOut: (_ wipeLocalData: Bool) -> Void
    @State private var needsSignIn = false

    var body: some View {
        Form {
            TotpSections(services: services, isOn: $isOn, needsSignIn: $needsSignIn)
        }
        .criaSurface()
        .tint(Color(.primary))
        .navigationTitle("Two-factor authentication")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Two-factor enabled", isPresented: $needsSignIn) {
            Button("OK") { onSignOut(false) }
        } message: {
            Text("The server ended all your sessions, including this one. You will need to sign in again.")
        }
    }
}

/// Inline feedback line: success in the success colour, failure in destructive.
struct AccountFeedback: View {
    let message: String
    let succeeded: Bool

    var body: some View {
        Text(message)
            .font(Theme.caption)
            .foregroundStyle(Color(succeeded ? ThemeToken.successText : ThemeToken.destructive))
    }
}

private struct ChangeEmailView: View {
    let services: AppServices
    @State private var newEmail = ""
    @State private var password = ""
    @State private var message: String?
    @State private var succeeded = false
    @State private var busy = false

    var body: some View {
        Form { fields }
            .criaSurface()
            .tint(Color(.primary))
            .navigationTitle("Email address")
            .navigationBarTitleDisplayMode(.inline)
    }

    private var fields: some View {
        Section {
            CriaTextField("New email address", text: $newEmail)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            SecureField("Current password", text: $password)
                .textContentType(.password)
            if let message { AccountFeedback(message: message, succeeded: succeeded) }
            Button("Update email") { Task { await submit() } }
                .disabled(busy || newEmail.isEmpty || password.isEmpty)
        } footer: {
            Text("The server may ask you to confirm the new address by email.")
        }
    }

    private func submit() async {
        if let problem = AccountValidation.emailAddress(newEmail) {
            message = problem
            succeeded = false
            return
        }
        busy = true
        defer { busy = false }
        do {
            try await services.api.updateEmail(newEmail: newEmail, password: password)
            message = "Email update requested"
            succeeded = true
            newEmail = ""
            password = ""
        } catch {
            message = ErrorMessage.text(for: error)
            succeeded = false
        }
    }
}

private enum TotpPhase {
    case loading, notEnrolled, enrolling, enabled
}

private struct TotpSections: View {
    let services: AppServices
    /// The state shown on the Security screen.
    @Binding var isOn: Bool?
    /// Set once two-factor is on: the server ends every session, so the parent asks the user to sign in again.
    @Binding var needsSignIn: Bool
    @State private var phase = TotpPhase.loading
    @State private var status: TotpStatus?
    @State private var qrImage: PlatformImage?
    @State private var passcode = ""
    @State private var disabling = false
    @State private var disablePassword = ""
    @State private var errorMessage: String?
    @State private var copied = false

    var body: some View {
        Group {
            switch phase {
            case .loading: Section { ProgressView() }
            case .notEnrolled: notEnrolledSection
            case .enrolling: enrollingSections
            case .enabled: enabledSections
            }
            if let errorMessage {
                Section { Text(errorMessage).font(Theme.caption).foregroundStyle(Color(.destructive)) }
            }
        }
        .task { await load() }
    }

    private var notEnrolledSection: some View {
        Section {
            Button("Set up two-factor") { Task { await enrol() } }
        } footer: {
            Text("Use an authenticator app such as Google Authenticator or Authy.").font(Theme.caption)
        }
    }

    private var enrollingSections: some View {
        Group {
            Section {
                if let qrImage {
                    Image(platformImage: qrImage).interpolation(.none).resizable().scaledToFit()
                        .frame(width: 180, height: 180).frame(maxWidth: .infinity)
                        .accessibilityLabel("Two-factor QR code")
                }
                if let secret = status?.secret {
                    LabeledContent("Secret") {
                        Text(secret).font(.system(.footnote, design: .monospaced)).textSelection(.enabled)
                    }
                    Button(copied ? "Copied" : "Copy secret", systemImage: "doc.on.doc") { copy(secret) }
                }
                if let link = status?.url.flatMap({ URL(string: $0) }) {
                    Link(destination: link) { Label("Open in authenticator app", systemImage: "arrow.up.forward.app") }
                }
            } header: {
                Text("Scan or enter the secret")
            } footer: {
                Text("Scan the QR code with your authenticator app, then enter the 6-digit code below.").font(Theme.caption)
            }
            Section("Confirm") {
                CriaTextField("6-digit code", text: Binding(
                    get: { passcode },
                    set: { value in passcode = TotpPasscode.sanitised(value) }
                ))
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                Button("Confirm and enable") { Task { await enable() } }
                    .criaProminent()
                    .frame(maxWidth: .infinity)
                    .disabled(!TotpPasscode.isComplete(passcode))
                    .listRowBackground(Color.clear)
            }
        }
    }

    private var enabledSections: some View {
        Group {
            Section {
                Label("Two-factor authentication is on", systemImage: "checkmark.shield")
                    .foregroundStyle(Color(.successText))
            }
            if disabling {
                Section {
                    SecureField("Current password", text: $disablePassword)
                    Button("Confirm turn off", role: .destructive) { Task { await disable() } }
                        .frame(maxWidth: .infinity)
                        .disabled(disablePassword.isEmpty)
                    Button("Cancel") { disabling = false; disablePassword = ""; errorMessage = nil }
                        .frame(maxWidth: .infinity)
                }
            } else {
                Section {
                    Button("Turn off two-factor", role: .destructive) { disabling = true }
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func load() async {
        do {
            let current = try await services.api.totpStatus()
            status = current
            phase = current?.enabled == true ? .enabled : .notEnrolled
            isOn = phase == .enabled
        } catch {
            phase = .notEnrolled
        }
    }

    private func enrol() async {
        errorMessage = nil
        do {
            status = try await services.api.enrollTotp()
            phase = .enrolling
            if let data = try? await services.api.totpQRCode() { qrImage = PlatformImage(data: data) }
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    private func enable() async {
        errorMessage = nil
        do {
            try await services.api.enableTotp(passcode: passcode)
            phase = .enabled
            isOn = true
            qrImage = nil
            passcode = ""
            needsSignIn = true
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    private func disable() async {
        errorMessage = nil
        do {
            try await services.api.disableTotp(password: disablePassword)
            phase = .notEnrolled
            isOn = false
            status = nil
            disabling = false
            disablePassword = ""
        } catch {
            errorMessage = ErrorMessage.text(for: error)
        }
    }

    private func copy(_ text: String) {
        Pasteboard.copy(text)
        copied = true
    }
}
