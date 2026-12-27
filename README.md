# Cria

Native iOS and macOS clients for [Vikunja](https://vikunja.io): an offline-first task manager written in Swift and SwiftUI.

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

- **macOS:** download `Cria-Nightly-macOS.dmg` from the rolling [`nightly` release](https://github.com/PocketCoder/cria/releases/tag/nightly). It isn't notarised, so right-click the app and choose **Open** the first time. It updates itself through Sparkle.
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

## License

MIT
