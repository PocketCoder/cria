# Remaining work

The native iOS and Mac apps are at parity with the archived Tauri app (`archive/tauri` branch) except for what is listed here. CI compiles every change; nightlies are tried by hand on an iPhone and a Mac, with no full parity audit yet.

## Deferred by the user

- Translation / i18n (both apps are English only; no server language setting row).

## Vikunja features not in the native apps

- OpenID Connect / SSO sign-in (blocks SSO-only servers), registration and password reset.
- Import / migration UI (Todoist, Trello, MS To-Do, TickTick, WeKan, Planka, Vikunja export, CSV with column mapping, import progress).
- Project and user webhooks.
- Emoji autocomplete, image alt text.
- Atom feed for notifications, admin panel.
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
- Live Activities beyond the running timer.
- Siri acting on on-screen items.

## Design system v2 (December 2026)

Coded: Newsreader reading face in the note editor, 12pt minimum text, three radii (`Theme.controlRadius`, `Theme.cardRadius`), deadline tint for due today or overdue with a flag icon, quieter completion (no burst; the row lingers about a second and a second tap undoes), task lists on the canvas (`criaTaskList()`), `CriaSectionHeading`, a solid Mac sidebar, and Today split into Today and This Evening (timed tasks from 18:00 by default; Settings > Dates & tasks moves or turns it off). 

Chosen and coded (options board, December 2026): a task opens in place as a card on iPhone and the Mac
(`InlineTaskCard`; All details, ⌘I, opens the full task: the floating inspector on the Mac, the pushed screen on iOS),
a Liquid Glass plus on iOS 26, flat hairline board cards, sidebar progress pies (Mac), When chips for start dates in
rows, and Cria colours in widgets. Kept: the Completed fold (no Logbook) and tap-only add (no drag to insert). The card
edits dates (repeat is in the Deadline sheet), star, priority, reminders (presets and a custom time),
labels and assignees in place, shows file and comment counts, and takes a quick comment. Progress pies show in the Mac sidebar and iOS
Browse.

Options round 2, all option A (December 2026):
- Time tracking (pro licence, API v2 only; hidden elsewhere): a timer button on the task card, the running timer above
  the iOS tab bar and in the Mac toolbar and menu bar, a Live Activity on iOS (Lock Screen and Dynamic Island, with
  Stop), today and total on the card, entries in All details (add by hand, edit start, end and note, delete). Not
  built: entries without a task, the timer in widgets, and reports.
- Quote reply: Reply quotes the whole comment (mentions flattened to plain `@name`); quotes show their author and a
  jump to the original, or "Deleted comment".
- Read and unread: a dot and a semibold title on rows, an Unread list (Browse, Mac sidebar), read on open. A comment
  does not change a task's `updated`, so the 30-second notification poll marks the task behind each new comment,
  mention or assignment unread; other changes arrive with the full task read. Vikunja has no "mark unread".
- Filters: both Vikunja's stored form (snake_case fields, label and project ids) and the typed form run on device,
  with the API-only fields (id, title, description, index, hex_color, bucket_id and others). Saved and view filters
  are converted to the stored form on save and back to titles on load.

Boards, chart and table (December 2026):
- Gantt: soft tinted bars with the title inside, progress, deadline flags, diamonds for deadline-only tasks, a readout
  while dragging, a task column on the Mac, Days, Weeks and Months, a Today button, and the list's section headings when
  the project has sections on. Not built: dragging a bar past the screen's edge does not scroll the chart, and dragging
  a row to another section does not change its section.
- Board: When chips, avatars, unread dots, "full" beside a full column's count, and a dashed landing slot. On iPhone a
  card drags to another column over its tab, at the screen's edge (the board turns), or straight onto the column in view.
- Table: no card behind the grid, hairlines, the list's own cell styles, When and Deadline columns, and an accent
  outline on the editable cell under the pointer.
- Quick add on iPhone: drawn as the open task card (ring, name, notes, subtasks). Only set fields show as chips; the rest
  are icons in the bar, with one round button that is Ramble on an empty card and send after that. Opened from Today it
  starts with today as the deadline. Not yet seen on a device: check the room between the chips and the bar.
- Task rows on iPhone: 44pt tall with no added list padding, subtasks joined to their parent by one line, and the open
  card lists its subtasks with "Add subtask" under them. Not yet seen on a device: check section spacing, larger text
  sizes and the keyboard over a card low on the screen.
  Press and hold, Add subtask opens the same card; on a board or the Gantt chart it is a small sheet (`SubtaskSheet`).
- Press and hold on a card, a Gantt bar or a list row (a right-click on the Mac): complete, add subtask, deadline,
  priority, move, duplicate, copy link and delete.

Liquid Glass review (December 2026), not yet seen on a device or a Mac: glass toasts, sync banner and formatting bar;
the running timer in the tab bar's accessory (iOS 26.1, a card before); bulk actions in the system bottom toolbar on
iOS; the iPad sidebar for tabs. Check first: the formatting bar's legibility over a form, and where the Undo toast sits.

## Release / platform

- Mac stable release: the channel ships from `release.yml` (self-signed, Sparkle `appcast.xml`). Still open: notarisation and a parity audit on a real Mac. Moving Tauri users across is not planned (there are none).

## Known limitations of what was built

- Mac quiet redesign (2026-11-20): project icons sync through `frontend_settings.cria` and show on the Mac and in iOS
  Browse only. Upcoming has no month groups (it is week-scoped). No font
  picker: the Mac UI sets SF sizes in place and only Onest Bold is bundled.
- Quick add's expanded syntax cannot read "every weekday" or "every mon, fri": Vikunja stores no set of weekdays.
- Mac palette is not on the shared `PaletteModel` (grouping logic duplicated).

## Done in the native-parity work

- Archived projects, link-share options, rich-text project description.
- iOS project reorder; Gantt and table row reorder; Gantt arrow keys on Mac.
- Notification bell; task subscribe.
- Kanban column collapse and ⌘-click, kanban cover images, nested kanban subtasks on Mac.
- Upcoming month grid; filter suggestions in view fields.
- Editor slash menu; Mac mention popover and inline image open (the Mac row hover preview was later dropped: it repeated the row).
- iPad palette and shortcuts: Ramble, photo and Settings in the palette; ⌘1 to ⌘9 follow the tab bar.
- Mac ⌃⌘↑ and ⌃⌘↓ move a task in a manually ordered project list.
- `created_by` in filters (usernames, matched through the creator ids Cria has seen and assignee rows).
- Bots (Vikunja 2.4+): list, create, turn off and on, delete, and each bot's own API tokens (Settings > Bots).
- AI assistants (MCP, Vikunja 2.7+): the server's endpoint and tokens made from its presets (Settings > AI assistants).
  Token permissions now use the names `/routes` lists, so `mcp` `access` can be granted by hand too.
- Server-synced default due time and default reminders.
- Interactive and lock-screen widgets, plus Control Centre add.
- Wider undo, with ⌘Z on Mac. Undo restores the original completion time, subtasks a repeating completion reset, and every card a Kanban drop renumbered; the relations-section done toggle is undoable.
- Archived projects refuse task edits locally (`CriaStoreError.projectArchived`) before anything is queued.
- Vikunja Quick Add Magic parity plus an expanded-syntax setting.
- Siri/Shortcuts on Mac with new intents; app icon badge on iOS.
- Settings and menu parity between iOS and Mac.
