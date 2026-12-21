# Remaining work

The native iOS and Mac apps are at parity with the archived Tauri app (`archive/tauri` branch) except for what is listed here. The native-parity work has only been compiled in CI, not run on a device or a Mac.

## Deferred by the user

- Translation / i18n (both apps are English only; no server language setting row).

## Vikunja features not in the native apps

- OpenID Connect / SSO sign-in (blocks SSO-only servers), registration and password reset.
- Import / migration UI (Todoist, Trello, MS To-Do, TickTick, WeKan, Planka, Vikunja export, CSV with column mapping, import progress).
- Time tracking (Vikunja 2.4+; may need a pro licence).
- Project and user webhooks.
- Comment reply with quote and "jump to original", emoji autocomplete, image alt text.
- Task read/unread status (v2 `task_unread_status`).
- `created_by` filter field; audit the rest of `FilterCompiler` against Vikunja's filter fields (saved filters run on device, so a missing field gives different results from Vikunja-web).
- Bot users, MCP tokens/endpoint (2.7), Atom feed for notifications, admin panel.
- Pending email change: resend or cancel.
- Clear stored notifications: Vikunja has no endpoint (only mark read).
- Live sync: the upstream WebSocket only pushes notifications and timers.
- Overview/home page (last viewed projects): replaced by Today by design.

## Todoist-style features not built

- Calendar layout / time blocking, with device calendar events (EventKit).
- Completed-tasks history (logbook) and productivity stats/streaks.
- List sections: a task changes section through its menu (Move to Section); dragging one row into another section is
  not built (drag reorders within a section). iOS shows the sections without folding or per-section New Task rows.
- Share extension on the Mac (no App Group there). Mac widgets (Today and the configurable List widget) are built but
  unverified on a real Mac: they reach the database through sandbox exceptions, not an app group.
- Mac Services menu ("Add to Cria"), Focus filters, Apple Watch app, task templates, tasks from PDFs or pasted text.
- Live Activities (only the system one for AI background runs exists).
- Siri acting on on-screen items.

## Design system v2 (December 2026)

Coded: Newsreader reading face in the note editor, 12pt minimum text, three radii (`Theme.controlRadius`, `Theme.cardRadius`), deadline tint for due today or overdue with a flag icon, quieter completion (no burst; the row lingers about a second and a second tap undoes), task lists on the canvas (`criaTaskList()`), `CriaSectionHeading`, a solid Mac sidebar, and Today split into Today and This Evening (timed tasks from 18:00, `DueDates.eveningHour`). Compiled only in CI.

Chosen and coded (options board, December 2026): a task opens in place as a card on iPhone and the Mac
(`InlineTaskCard`; All details, ⌘I, opens the full task: the floating inspector on the Mac, the pushed screen on iOS),
a Liquid Glass plus on iOS 26, flat hairline board cards, sidebar progress pies (Mac), When chips for start dates in
rows, and Cria colours in widgets. Kept: the Completed fold (no Logbook) and tap-only add (no drag to insert). The card
edits dates (repeat is in the Deadline sheet), star, priority, reminders (presets; custom times in All details),
labels and assignees in place; files and comments are in All details. Progress pies show in the Mac sidebar and iOS
Browse.

## Release / platform

- Mac stable release: the channel ships from `release.yml` (self-signed, Sparkle `appcast.xml`), and installed Tauri builds are offered the native app through `update.json`. Still open: notarisation, a parity audit on a real Mac, and moving Tauri users' unsynced edits and credentials across (they sign in again). The native app needs macOS 15, so Tauri users on older macOS get an update that will not launch.
- Nothing from the native-parity branch has been run on a device or a Mac; CI is the only check.

## Known limitations of what was built

- Mac quiet redesign (2026-11-20): project icons sync through `frontend_settings.cria` and show on the Mac and in iOS
  Browse only. Upcoming has no month groups (it is week-scoped). No font
  picker: the Mac UI sets SF sizes in place and only Onest Bold is bundled.
- Archived projects: opening one only labels it read-only; edits are not blocked locally (the server rejects them).
- Undo does not cover the relations-section done toggle.
- Undoing a reopen sets `done_at` to now; undoing a repeating-task completion does not re-mark subtasks that were reset; Kanban undo restores only the moved card's bucket and position.
- Default due time is not applied to a view's initial due date.
- Mac time stepper for default due time saves on every step (no debounce).
- A task whose cover attachment is deleted keeps a stale cover id until the next pull.
- Quick add follows Vikunja's Quick Add Magic exactly, so the old extras are gone (`yesterday`, `tmrw`, part-of-day words, bare `5pm`, "in N minutes/years", "every monday", "every weekday"); they could return under the expanded-syntax setting.
- Mac palette is not on the shared `PaletteModel` (grouping logic duplicated).
- iPad palette has no Ramble, photo or settings commands; iPad ⌘1 to ⌘3 are fixed to Today, Upcoming and Inbox.
- Mac menu items Teams and New Saved Filter are not hidden for link-share sessions.
- No keyboard "move task up/down" on the Mac.

## Done in the native-parity work

- Archived projects, link-share options, rich-text project description.
- iOS project reorder; Gantt and table row reorder; Gantt arrow keys on Mac.
- Notification bell; task subscribe.
- Kanban column collapse and ⌘-click, kanban cover images, nested kanban subtasks on Mac.
- Upcoming month grid; filter suggestions in view fields.
- Editor slash menu; Mac mention popover and inline image open (the Mac row hover preview was later dropped: it repeated the row).
- iPad palette and shortcuts.
- Server-synced default due time and default reminders.
- Interactive and lock-screen widgets, plus Control Centre add.
- Wider undo, with ⌘Z on Mac.
- Vikunja Quick Add Magic parity plus an expanded-syntax setting.
- Siri/Shortcuts on Mac with new intents; app icon badge on iOS.
- Settings and menu parity between iOS and Mac.
