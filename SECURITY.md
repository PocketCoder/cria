# Security model

Cria is a local-first iOS and macOS client for a self-hosted Vikunja server. This documents how credentials and user
data are protected, and the known gaps. Paths are under `ios-native/`.

## In transit

- Credentialed requests go over **HTTPS**. `guardDestination` (`CriaKit/Sources/CriaKit/API/HTTPCore.swift`) refuses
  to send credentials to any origin that is not `https://` or a loopback address, so the token cannot leak over plain
  HTTP even by misconfiguration.
- 2FA/TOTP is supported: the server's TOTP-required answer prompts for the code.
- On a `401`, a password session first exchanges its refresh token for a fresh one and retries
  (`refreshSession` in `CriaKit/Sources/CriaKit/Auth/AuthSession.swift`). Three consecutive auth failures clear the
  session and return to the sign-in screen.

## Credentials at rest

- The credential is stored in the **Keychain** (`KeychainSlot` in `CriaKit/Sources/CriaKit/Auth/CredentialStore.swift`)
  with `kSecAttrAccessibleAfterFirstUnlock`, so background sync and reminders work while the device is locked after
  its first unlock. The password is never stored.

## User data at rest

- The local SQLite database (tasks, descriptions, comments) is **unencrypted**. The perimeter is OS-level disk
  encryption (FileVault on macOS, iOS Data Protection) plus the app sandbox or file permissions.

## Rendering server content

- HTML synced from the server (task descriptions, comments) goes through an allow-list sanitiser
  (`CriaKit/Sources/CriaKit/Html/HTMLSanitizer.swift`) before it is displayed: unknown tags are dropped, and
  `script`, `style`, `iframe` and similar elements are removed with their content.

## Privacy

- Only the user's chosen Vikunja server is contacted; no telemetry.
- Shopping-list photo recognition uses Apple's Vision framework on the device, and the AI features use Apple's
  on-device model. Images and text are not sent to a third party.
- Dictation (Ramble) uses speech recognition on the device only. Where a language has none, it is refused rather than
  sent to Apple.

## The archived Tauri app

The Tauri app on the `archive/tauri` branch has its own security notes in that branch's `SECURITY.md`. It is no longer
maintained.
