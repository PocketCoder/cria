# Cria

Native iOS and macOS clients for [Vikunja](https://vikunja.io): an offline-first task manager written in Swift and SwiftUI.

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

## Install

- **macOS:** download `Cria-Nightly-macOS.dmg` from the rolling [`nightly` release](https://github.com/PocketCoder/cria/releases/tag/nightly). It isn't notarised, so macOS blocks the first launch: try to open it once, then go to **System Settings > Privacy & Security**, scroll to **Security** and click **Open Anyway** (the button is there for about an hour after the attempt). Needs macOS 15 or later. It updates itself through Sparkle.
- **iOS:** sideload with SideStore. Add `https://pocketcoder.github.io/cria/sidestore.json` as a source to install and get updates. Each release also attaches its unsigned `.ipa`.

## Building

Needs a Mac with Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
cd ios-native/CriaApp && xcodegen generate
open CriaApp.xcodeproj   # pick the CriaApp (iOS) or CriaMac scheme and Run
```

```sh
cd ios-native/CriaKit && swift test
```

More in [`ios-native/README.md`](ios-native/README.md). What is left to do is in [`REMAINING.md`](REMAINING.md).

## Versioning

The version lives in [`VERSION`](VERSION). Bump it with `scripts/bump.sh <patch|minor|major|X.Y.Z>`.

## The Tauri app

The earlier Tauri 2 and React app (desktop, and a deprecated iOS build) is kept on the [`archive/tauri`](https://github.com/PocketCoder/cria/tree/archive/tauri) branch. It is no longer built or updated.

## Licence

[AGPL-3.0-or-later](LICENSE), the same as Vikunja. The bundled Onest and Newsreader fonts are under the SIL Open Font License.
