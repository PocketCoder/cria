# Cria — agent guide

**Cria** is a native iOS and macOS client for [Vikunja](https://vikunja.io), written in Swift and SwiftUI. All code is
in `ios-native/`. This file is the implementation cheat-sheet: commands, conventions, and the hard-won gotchas a fresh
session needs before touching code.

> This file is `AGENTS.md` (the cross-tool convention). Claude Code loads it
> automatically when no `CLAUDE.md` is present. Keep it as the single source
> of agent context — don't re-add a `CLAUDE.md` or the two will diverge.

The earlier Tauri 2 + React app (desktop, and a deprecated iOS build) is archived on the `archive/tauri` branch, with
its own AGENTS.md. It is not built, tested or released, and `main` and `dev` hold only the Swift apps.

## Pull requests and CI

Actions minutes are limited, so don't spend them on unfinished work.

- Open PRs as drafts. Test locally, get the PR reviewed, then mark it ready. CI skips drafts.
- If CI fails, read the log before retrying.
- After 2 CI tries per task, stop and tell the user what broke.
- Never delete, skip or weaken a test, and never push with `--no-verify`.

## Commands

```sh
cd ios-native/CriaApp && xcodegen generate     # regenerate CriaApp.xcodeproj from project.yml
cd ios-native/CriaKit && swift test            # CriaKit unit tests
cd ios-native && swiftlint lint --strict       # what CI runs
scripts/bump.sh <patch|minor|major|X.Y.Z>      # bump VERSION
git config core.hooksPath .githooks            # once per clone: turns on the pre-push checks
scripts/screenshots.sh <ios|mac>               # marketing screenshots, into screenshots/ (needs a Mac)
```

App builds need Xcode on a Mac (see `ios-native/README.md`). **Always** run `swift test` and `swiftlint lint --strict`
before declaring a change done where you can; macOS CI is the gate for the app targets.

The pre-push hook (`.githooks/pre-push`) runs lint, type checks and tests for what a push changes. Off a Mac it can only
lint (if SwiftLint is installed) and says what it did not run.

## Current state

The version is in [`VERSION`](VERSION), the only version source: CI reads it for the nightly and release builds.
Bump it only with `scripts/bump.sh`. What is missing or planned is in [ROADMAP.md](ROADMAP.md);
design decisions and device checks still to do are in [docs/DEVELOPMENT-NOTES.md](docs/DEVELOPMENT-NOTES.md).

**Known gaps / deferred:**
- **Live sync (WebSockets)** not built; sync is a periodic poll. Vikunja's socket
  (`/api/v1/ws`, checked against upstream `main` 2026-10-12) pushes only
  `notification.created` and pro-licence `timer.*`, with no task, project,
  label or comment events, so true live sync isn't possible upstream.
- **Mac stable channel:** tag releases ship "Cria" (`io.cria.app`, Sparkle feed `appcast.xml` on gh-pages), self-signed
  and not notarised.

## Native Swift iOS app (`ios-native/`)

`CriaKit/` is a Swift package with all logic (data, API, sync, parsers) and `swift test` coverage; `CriaApp/` is the
SwiftUI app, generated with XcodeGen, with a small unit-test target of its own (`CriaAppTests/`). CI ([ci.yml](.github/workflows/ci.yml)) runs `swiftlint lint --strict`,
`swift test`, the app tests and a Mac build on each push to `dev`; once a day it builds an unsigned `.ipa` (`io.cria.app.swift`) and the `publish-nightly`
job attaches it to the rolling `nightly` release (which also holds the Mac build) and writes the SideStore source
(`sidestore.json`). Tagged releases attach the `.ipa` and the Mac app (the same `build` job).

- **Migrations** live in `CriaKit/Sources/CriaKit/Resources/Migrations/`. Forward-only: never edit a shipped file, add a
  new one.
- **App Group:** a build with `CODE_SIGNING_ALLOWED=NO` carries no entitlements, and SideStore only creates the App Groups
  it finds in them, so CI runs `scripts/add-entitlements.sh` on the `.app` before zipping it. SideStore then renames the
  group (`group.io.cria.app.<team id>`): use `CriaPaths.dataDirectory()` and `sharedDefaults()`, never the literal name.
- **Dates:** all date maths use `Calendar.cria` (Gregorian in the device zone), never `Calendar.current`. Server and
  local timestamps can carry different offsets, so compare instants (`DueDates.parse`, `julianday()` in SQL),
  never ISO text.
- **Errors shown to the user** go through `ErrorMessage.text(for:)` (CriaKit `API/ErrorMessage.swift`), never
  `String(describing:)` or `"\(error)"`, which print type dumps for some errors. A new error type should conform to
  `CustomStringConvertible` (or `LocalizedError`) with a sentence a user can act on. Logs keep the raw description.
- **Failed actions** are never dropped with `try?`: show the error with `.failureAlert(message:)`
  (`Design/FailureAlert.swift`) or in the screen's own error text. Mac commands set `MacActions.failure`.
- **Empty states** must not claim "nothing here" before data has arrived: `CriaStore.hasPulledTasks()` says whether a
  task pull has ever stored anything on this device.
- **Design v2:** radii come from `Theme.controlRadius` (8) and `Theme.cardRadius` (14 Mac, 22 iOS), never literals;
  no text below 12pt (icon glyphs aside); task lists use `criaTaskList()` and `CriaSectionHeading`. iOS task rows
  set their own insets (`TaskRowInsets`): left to the system, a plain list adds about 15pt above and below each row. Notes use the
  Newsreader reading face (`ReadingType`, fonts in `CriaApp/Fonts/`, OFL). Due chips turn red only when
  `DueDates.isDeadlinePressing` (today or overdue). A list row opens in place as `InlineTaskCard` through the
  shell's `\.inlineTaskState`; set it to nil where rows must open the task directly (the Mac inspector does).
- **Task dates:** `due_date` is "Due" and alone decides the day a task falls under; `start_date` is "Starts", muted, and hidden
  on the due day. Never call them "Deadline" or "When". Their words come from `TaskDateText`, their chips from `CriaChip.due`
  and `.start`, and one `DateSheet(task:editing:)` edits both.
- **Symbols, glass and motion:** Due is `TaskSymbol.due` (calendar), Starts is `TaskSymbol.start`, Priority is
  `TaskSymbol.priority` (exclamation mark), the star is only a favourite and the flag only the timeline's due marker.
  Toasts use `floatingGlass()`. Anything that slides, grows or scrolls animates with `withMotion` or
  `.motion(_:value:)`, and enters with `slideTransition()`, which honour Reduce Motion.
- **Accessibility:** small iOS buttons need a 44pt tap area: `touchExpanded` widens one by set amounts, `criaHitTarget()`
  brings one up to 44pt. Text on a surface uses the `...Text` tokens; `ThemeTokensTests` holds the contrast minimums,
  Increase Contrast included.
- **Settings:** a topic is a set of sections written once in `Settings/`, shown by the iPhone in a `SettingsScreen` and by
  the Mac as a pane of `MacSettingsView`. Rows that open a screen use `SettingsLinkRow` (a push on iOS, a sheet on the Mac).
  Build a `Binding(get:set:)` as a property, not inside `body`: inline ones have crashed the Mac compiler.
- **Notification permission** is asked for only from a user's action, through `NotificationPermission`, never by a scheduler.
- **Linux:** the app cannot be compiled on Linux. `CriaKit` can with a Swift toolchain if the Keychain (`Security`),
  Darwin notifications, `FoundationNetworking` imports and a few CoreFoundation calls are stubbed in a scratch copy;
  macOS CI is the gate.

## Native macOS app (`ios-native/CriaApp/CriaMac/`)

The desktop app (what is left: [ROADMAP.md](ROADMAP.md)). Same XcodeGen
project and `CriaKit` as iOS; the `CriaMac` target compiles `CriaMac/` plus the iOS app's `CriaApp/` sources (see the
`excludes` in `project.yml`). Minimum macOS 15. Not sandboxed; no app group, so the database is in
`Application Support/<bundle id>/Native/`. Nothing here compiles on Linux: without a Mac, CI (the
`test` job in `ci.yml`) is the only compiler. Nightlies are tried by hand on an iPhone and a Mac.

- **Shared code, one rule:** a change to `CriaApp/CriaApp/` must keep iOS identical. Prefer `Platform/PlatformTypes.swift`
  (`PlatformImage`, `Pasteboard`, `ExternalLink`, `Haptics`) and `Platform/MacShims.swift` (macOS-only stand-ins for
  iOS-only SwiftUI API under the same names, so call sites stay untouched) over scattering `#if`. UIKit imports are
  `#if canImport(UIKit)`. A name an iOS framework already uses can't be a new protocol requirement (`UIView` has
  `isFocused`, hence `EditorSurface.holdsKeyboardFocus`).
- **Editor:** `EditorController`, `EditorStyling` and the paragraph rules are shared; they talk to the text view through
  `EditorSurface`. `Editor/EditorTextView.swift` is the UIKit host, `CriaMac/Editor/MacEditorTextView.swift` the AppKit
  one. Never rename `EditorStyling.typingAttributes` when renaming the surface's `typing` property.
- **Widgets:** `CriaWidgets/` builds twice, as the iOS extension and as `CriaWidgetsMac` (embedded in the Mac app). The
  Mac one is sandboxed (WidgetKit requires it) with no app group, so `CriaWidgetsMac.entitlements` grants
  temporary-exception access to `Application Support/<bundle id>/Native/` for each flavour and to the
  `group.io.cria.app` preferences domain, and `CriaPaths` resolves the host app's folder from inside the extension. A
  new flavour (bundle id) needs its path added there. The app and its extension share `CRIA_BUNDLE_ID` (CI sets it for
  the nightly); never override `PRODUCT_BUNDLE_IDENTIFIER` on the command line, it would reach the extension too.
- **Updates and quick add:** Sparkle is wired with the EdDSA public key set in `project.yml`
  (`CRIA_SPARKLE_PUBLIC_KEY`; the private half is the `SPARKLE_PRIVATE_KEY` Actions secret); `MacUpdater` only starts
  with a key. The global hotkey opens a floating quick-add panel (`QuickAddPanel.swift`), not the main window.
- **Quitting:** `MacAppDelegate.applicationShouldTerminate` ends the edit in every window, so an editor that saves when it
  loses the keyboard is saved on ⌘Q and on a Sparkle relaunch. One that does not must save on
  `NSApplication.willTerminateNotification`.
- **Mac shell:** `MacShellView` (three columns), `MacActions` (selection, menus, palette), `MacCommands`, `MacKeyboard`
  (`g`-sequences, task keys). Shared task rows select into the detail column through the `\.taskOpener` environment
  value; `TaskDetailView` carries out menu and key commands posted as `TaskCommand` notifications. Reminder and
  summary schedulers run from `MacBackground`, not the window, so they survive closing to the menu bar.
- **Reading CI failures:** `get_job_logs` output is huge; save it to a file and grep for ` error: `. A Swift compiler
  crash (`IRGenRequest`, `report_fatal_error`) names the file in "While evaluating request"; rewrite the construct
  (a `Binding(get:set:)` in `MacSettingsView` did it once).
- **CI layout:** [ci.yml](.github/workflows/ci.yml) does tests, nightlies and releases. GitHub often has no Mac free, so
  each run has at most one Mac job; keep it that way. `plan` (Linux) decides what to do and what changed.
  - **Tests:** a push to `dev` or a pull request (not a draft) runs `test` (SwiftLint, CriaKit tests, iOS app tests, Mac build). It
    skips what the change cannot affect, comparing with the last push whose run was green, so a green run means
    everything up to that commit is tested. A pull request tests only what `scripts/ci-select.sh` picks, and anything
    it does not recognise runs everything. A push to `main` runs everything. The test job builds the Mac
    app for arm64 only. Don't boot the simulator early: on the runner it slowed lint and the CriaKit tests more than it saved.
  - **Nightly:** at 00:00 UTC, or by hand (`gh workflow run ci.yml --ref dev -f nightly=true`) and never from anything
    else. `plan` checks that `dev` has passed, `build` makes the real thing (unsigned `.ipa`; signed, packaged,
    launch-checked `Cria (Nightly)` DMG and zip, signed for Sparkle), and `publish-nightly` writes the rolling `nightly`
    release, `nightly-appcast.xml` and `sidestore.json`. Each app is built only if it changed since the commit it was
    last published from (the tags `nightly-ios` and `nightly-mac`; delete one to force that app's build).
  - **Release:** a `v*` tag runs the same `build` job for the stable apps, then `publish-release`. To release a tag
    again: `gh workflow run ci.yml --ref main -f tag=vX.Y.Z`.
  - Build numbers are that workflow's run number, and a lower one would break updates, so never rename or split `ci.yml`.
  - `retry.yml` starts a run again when GitHub had no runner for a job. It and the schedule are read from `main`, so a
    change to them does nothing until `main` has it.
  - Shared setup lives in `.github/actions/apple-setup`. `screenshots.yml` (milestone tags, or by hand) and
    `pr-label.yml` are separate. Actions are pinned by commit SHA with the version in a comment, which Dependabot updates.

## Sync rules

| Concern | Sync path | User path |
|---|---|---|
| Function name | `upsertXFromServer` | `createX`, `updateX`, `deleteX` |
| Caller | the pull (`Sync/Pull.swift`) | a screen's action |
| `dirty` column | always `0` | set to `1` |
| Outbox entry | no | yes |
| `store.bus.notify(...)` | **never** inside the upsert; the coordinator announces once per step | **always** |

- Sync upserts must **respect a pending local delete** (`dirty=1 && deleted=1`) and skip overwriting the row, or the
  pull brings a deleted task back until the outbox push catches up.
- `local_id` is a client-side UUID; `server_id` is `NULL` until the first successful sync. Foreign keys reference
  `local_id`, so offline creates work.
- Every syncable table has `updated_at`, `synced_at`, `last_synced`, `dirty`, `deleted`. `last_synced` (a JSON
  snapshot) feeds conflict detection.
- Before sending an edit to a task, project or label, the executor reads the server's copy
  (`CriaStore.serverCopyDiverged`). If it cannot be read, the edit stays queued and is retried, never sent blind. If it
  differs, the edit waits as a conflict for the user (`ConflictSheet`), and `healOrphanedSyncFlags` must leave such rows
  alone.
- A pull carries on past a project, board or row it cannot fetch or read, and notes it in `SyncIssues`, which the
  coordinator shows in the sync status. Don't swallow such an error with `try?`.
- Executors switch over `OutboxOp` (`OutboxRow.operation()`); an operation one does not handle throws, so it is
  dead-lettered instead of dropped.
- The outbox drains FIFO with exponential backoff; ops that keep failing go to the dead-letter table, shown in the
  Outbox screen. An update held by an open conflict (and later ops on the same item) is stepped over, not waited for.
- A row with an unresolved conflict stays `dirty` until the user chooses: never clear it, that loses their side.
- Creates go through `recoverCreate` (`Sync/CreateRecovery.swift`), which looks for the item on the server when an earlier
  attempt got no answer. A new create executor must too, or a lost reply makes a duplicate.
- The database belongs to one account (`account_owner`, `Account/AccountOwner.swift`). `AppModel` checks it at sign-in and
  sets `SignedInFlag` only afterwards; unsent changes of another account are never sent, the user is asked.

## Vikunja server behaviour

### Verb semantics (v1 and v2)

v1: `GET = read`, **`PUT = create`**, **`POST = update`**, `DELETE = delete`.
v2 (Vikunja 2.7.0+): `POST = create`, `PUT = full replace`, `PATCH` = merge-patch
(`application/merge-patch+json`), `DELETE` answers 204, lists are `{ items, total_pages, ... }`, errors are
problem+json, the search parameter is `q`. The per-route table is in `CriaKit/Sources/CriaKit/API/ApiRoutes.swift`;
the version decision (`/info` version >= 2.7.0 means v2, plus the "Force API v1" setting) is `ApiVersionPolicy` in
`API/ApiVersion.swift`. Other v2 facts: a validation error is 422 (TOTP-required stays 412 / code 1017);
`PUT /notifications/{id}` needs `{ "read": true }`; the bucket move body is a `TaskBucket` with `task_id` (bucket
and view come from the URL); attachment upload is field `files`; renamed paths are `/projects/{p}/users/search?q=`,
`/avatar/{username}` and `POST /logout`. The client sends task, project and team updates as a full v2 `PUT` (no
merge-patch yet), so **never send a v2 `PUT` a partial body**. v1 stays supported until Vikunja 4.0.

### `/tasks` rejects `sort_by=position`

`sort_by=position` returns **HTTP 400** outside a view context: positions are per view. Sort locally and pass no
`sort_by`. Verify before adding other `sort_by` values.

### The "no date" sentinel

The server serialises missing timestamps as `"0001-01-01T00:00:00Z"`. `normaliseDate()` (`Domain/Common.swift`) maps
it to `nil` on the way in. Never display the raw value.

### Task body quirks

All in `Sync/TaskBody.swift`: `hex_color` sent raw (a `#` causes a 500), `is_favorite` always sent (omitting it breaks
un-favourite), repeat fields sent explicitly, `project_id` included on a move. `percent_done` is stored by the server
as 0 to 1.

### Settings writes are full-object replaces (silent data loss)

`POST /user/settings/general` does **not** patch. Its handler copies *every* field of the request body onto the user
record, so any field you omit is written back as its Go zero value, silently wiping the stored `name`,
`default_project_id`, `week_start`, language, timezone and reminder flags. `frontend_settings` is stored verbatim;
Vikunja-web keeps its own snake_case keys there. When upstream behaviour is in doubt, read the Go source
(`https://github.com/go-vikunja/vikunja`, shallow-clone `--depth 1` into an empty scratch directory outside the repo;
never run its scripts).

**Rule:** every settings write goes through `UserSettingsService.save(_:)` (`Sync/UserSettingsService.swift`) with a
single-field `SettingsChange`. On v2.7.0+ it sends a `PATCH` merge-patch naming only the change; older servers (404,
405, 501 or a non-JSON 2xx) fall back to `GET /user`, apply only the change, then POST the whole object, and a failed
GET sends nothing. Saves run one at a time. Never build a body from cached settings: another client may have changed
them since.

## Conventions

### Branching

Work happens on `dev`: the maintainer's own changes, AI sessions included, are committed straight to it unless they say
otherwise. Contributors use `feature/<name>` or `fix/<name>` branches off `dev`, and PRs target `dev`. `main` is only
ever fast-forwarded to a commit of `dev` that CI has passed, so the two never diverge.

### Settings

A setting isn't done until something reads it. A persisted toggle with no consumer looks like it works but does
nothing: that's a bug, not a half-feature. If wiring is out of scope, list the control as a known gap in
ROADMAP.md.

### Keychain prompts after updates (signing identity)

macOS ties keychain "Always Allow" to the app's code identity. Ad-hoc signed
builds get a new identity every build, so each update re-prompts. Release and
nightly workflows sign with a stable self-signed cert when the
`APPLE_CERTIFICATE`, `APPLE_CERTIFICATE_PASSWORD` and `APPLE_SIGNING_IDENTITY`
secrets exist (generate with `scripts/make-signing-cert.sh`; generic subject,
no personal info); otherwise they fall back to ad-hoc. 

## Cutting a release

1. On `dev`: `scripts/bump.sh <patch|minor|major|X.Y.Z>`. Commit and push.
2. When CI is green, move `main` to it: `git push origin dev:main`.
3. On that commit: `git tag vX.Y.Z && git push origin vX.Y.Z`. The `v*` tag triggers `.github/workflows/ci.yml`, which
   checks `VERSION` against the tag, waits for CI to have passed for that commit, builds the unsigned iOS `.ipa` and the Mac app, creates the GitHub Release and,
   for the highest version without a `-` suffix, writes `appcast.xml` on gh-pages (releasing an older tag again leaves
   the feed alone, or Sparkle would downgrade everyone).
   **Push tags standalone** (`git push origin vX.Y.Z` only): GitHub can drop the tag event when branch and tag refs
   are pushed together.

A milestone tag (`vX.N.0`, not a patch or a prerelease) also runs `.github/workflows/screenshots.yml`. Run it by hand
after changing the capture code. It attaches marketing screenshots of the iPhone and Mac apps to its own run, apart
from the release so it can never block one. `scripts/screenshots.sh <ios|mac>` lists the scenes. A Debug build started
with `-MarketingCapture <scene>` (`CriaApp/Marketing/MarketingCapture.swift`) runs on `DemoServer` (`CriaKit/Demo/`),
which answers the app's requests from invented data. The SideStore source (`ci.yml`) lists whatever is in
`screenshots/ios`; refresh that folder by committing a run's artifacts. Keep all of it inside `#if DEBUG`, and add new
demo content there when a screen needs it.

Versioning is plain `0.x.y`; minor per milestone, patch for fixes.

## User preferences observed

- Tight, low-noise updates between tool calls. End-of-turn summaries one or
  two sentences.
- Commits at milestone boundaries; intra-milestone commits still small,
  self-contained, atomic.
- "Don't add features beyond what the task requires" — keep scope tight to the
  exit criteria. Defer nice-to-haves explicitly.
- Paste-back diagnostics over speculative fixes. When something hangs or
  fails, surface the actual error / network response rather than guessing.
