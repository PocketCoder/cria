<p align="center">
<img src="https://raw.githubusercontent.com/PocketCoder/cria/main/ios-native/CriaApp/CriaApp/Assets.xcassets/AppIcon.appiconset/icon-1024.png" alt="Cria app icon, a smiling llama" width="112">
</p>

<h1 align="center">Cria</h1>

<p align="center">
A native, offline-first iPhone and Mac app for <a href="https://vikunja.io">Vikunja</a>, the self-hosted task manager.
</p>

<p align="center">
<a href="https://github.com/PocketCoder/cria/releases/latest"><img src="https://img.shields.io/github/v/release/PocketCoder/cria" alt="Latest release"></a>
<a href="https://github.com/PocketCoder/cria/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/PocketCoder/cria/ci.yml?branch=main&label=CI" alt="CI status"></a>
<a href="https://github.com/PocketCoder/cria/blob/main/LICENSE"><img src="https://img.shields.io/badge/licence-AGPL--3.0-blue" alt="Licence: AGPL-3.0"></a>
</p>

<p align="center">
<a href="https://github.com/PocketCoder/cria/releases/latest/download/Cria-macOS.dmg"><b>Download for Mac</b></a> ·
<a href="#iphone"><b>Install on iPhone</b></a> ·
<a href="#good-to-know"><b>Good to know</b></a>
</p>

Cria is an independent project, not made by the Vikunja team. Much of it is written with AI tools.

## Screenshots

<a href="https://github.com/PocketCoder/cria/blob/main/screenshots/mac/03-board.png"><img src="https://raw.githubusercontent.com/PocketCoder/cria/main/screenshots/mac/03-board.png" alt="The Mac app showing a project board" width="100%"></a>

<p>
<a href="https://github.com/PocketCoder/cria/blob/main/screenshots/ios/01-today.png"><img src="https://raw.githubusercontent.com/PocketCoder/cria/main/screenshots/ios/01-today.png" alt="Today on iPhone, with a This Evening group" width="24%"></a>
<a href="https://github.com/PocketCoder/cria/blob/main/screenshots/ios/02-quick-add.png"><img src="https://raw.githubusercontent.com/PocketCoder/cria/main/screenshots/ios/02-quick-add.png" alt="Quick add recognising a date, label, project, and priority" width="24%"></a>
<a href="https://github.com/PocketCoder/cria/blob/main/screenshots/ios/03-board.png"><img src="https://raw.githubusercontent.com/PocketCoder/cria/main/screenshots/ios/03-board.png" alt="A project board with cover images" width="24%"></a>
<a href="https://github.com/PocketCoder/cria/blob/main/screenshots/ios/04-task.png"><img src="https://raw.githubusercontent.com/PocketCoder/cria/main/screenshots/ios/04-task.png" alt="A task with formatted notes" width="24%"></a>
</p>

More in [`screenshots/`](https://github.com/PocketCoder/cria/tree/main/screenshots). The people and tasks are invented.

## Features

- **iOS** and **macOS** apps from one codebase in [`ios-native/`](ios-native/), sharing the `CriaKit` package (data, API, sync).
- **Offline-first**: a local SQLite database, synced in the background.
- **Rich task editing**: formatted descriptions, natural-language quick add, pickers for priority, dates, labels, assignees, colour and repeat.
- **Reminders**: scheduled with the OS, so they arrive when the app is closed.
- **Conflict resolution**: local changes that clash with server updates are surfaced, not overwritten.
- **Sync engine**: an outbox drained in order with exponential backoff, and a dead-letter queue for changes that keep failing.
- **Vikunja features**: saved filters, project sharing and teams, @mentions, the notification inbox, Kanban, table and Gantt views, attachments and comments.
- **On-device AI** (where Apple Intelligence is available): Ramble, subtask suggestions and comment summaries. Nothing leaves the device.

## Good to know

- **Your server needs HTTPS.** Cria won't send your sign-in details over plain `http://`, even on a home network. The
  only exception is a server on the same device.
- **No SSO (OpenID Connect) yet.** Sign in with a username and password (two-factor codes work) or an API token.
- **Not on the App Store.** The iPhone app is sideloaded, and the Mac app isn't notarised.
- **Needs iOS 17 or macOS 15**, or later. English only.
- **It's still 0.x**, so expect some rough edges. What's missing is in the [roadmap](ROADMAP.md).

## Install

### Mac

1. Download [`Cria-macOS.dmg`](https://github.com/PocketCoder/cria/releases/latest/download/Cria-macOS.dmg) and drag Cria into Applications.
2. Open it. macOS blocks the first launch, because the app isn't notarised.
3. Go to **System Settings > Privacy & Security**, scroll to **Security**, and click **Open Anyway**. The button is there
   for about an hour after you try to open the app.

Cria then updates itself through Sparkle.

### iPhone

Add this source in [SideStore](https://sidestore.io), then install Cria from it:

```
https://pocketcoder.github.io/cria/sidestore.json
```

The source follows the nightly builds. To stay on a stable version, sideload `Cria-iOS-unsigned.ipa` from the
[latest release](https://github.com/PocketCoder/cria/releases/latest) instead.

### Nightly builds

The [`nightly` release](https://github.com/PocketCoder/cria/releases/tag/nightly) has the newest build of both apps, made once a day when something has changed. The Mac one installs separately, as
"Cria (Nightly)". Expect bugs.

## Building

Needs a Mac with Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
cd ios-native/CriaApp && xcodegen generate
open CriaApp.xcodeproj   # pick the CriaApp (iOS) or CriaMac scheme and Run
```

```sh
cd ios-native/CriaKit && swift test
```

More in [`ios-native/README.md`](ios-native/README.md).

## Contributing

Bug reports and ideas are welcome: [open an issue](https://github.com/PocketCoder/cria/issues/new/choose). To change the code, read
[`CONTRIBUTING.md`](CONTRIBUTING.md) first.

## Versioning

The version lives in [`VERSION`](VERSION). Bump it with `scripts/bump.sh <patch|minor|major|X.Y.Z>`.

## The Tauri app

The earlier Tauri 2 and React app (desktop, and a deprecated iOS build) is kept on the [`archive/tauri`](https://github.com/PocketCoder/cria/tree/archive/tauri) branch. It is no longer built or updated.

## Licence

[AGPL-3.0-or-later](LICENSE), the same as Vikunja. The bundled Onest and Newsreader fonts are under the SIL Open Font License.
