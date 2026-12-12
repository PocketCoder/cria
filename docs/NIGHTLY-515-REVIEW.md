# Cria (Nightly) 515 review, 2026-12-07

Build `0.15.0-nightly.515` (`70ad490`, = `dev` HEAD), macOS, symbolicated with the release dSYMs.
Measured with `top` (1 s), `sample`, `heap`, `footprint`. The app was driven through accessibility, which makes
SwiftUI build its accessibility tree, so the CPU figures for view switches run high (about 20% of main-thread
time was accessibility work).

## Resource usage

| State | CPU | Memory | Verdict |
|---|---|---|---|
| Idle, 10 days up | 0%, main thread parked | 128 MB | Fine |
| Sync poll (60 s) | ~18% for 1 s, background threads only | flat | Fine |
| Switch to Kanban (≈30 tasks) | ~80% for 2 s | +15 MB | High for the size |
| Switch to Table / Gantt | 40 to 50% for 1 to 2 s | | |
| Open a task (detail pane) | 64 to 81% for 2 s | | |
| After repeated view loops | | settles at 160 MB (peak 188 MB) | No leak |

Main-thread time during switches is SwiftUI/AppKit layout and rendering of the whole hosting view
(`NSHostingView.layout`, `CA::Transaction::commit`, display list). Cria's own functions are under 2% of it, so there
is no single hot function. The app-level waste found:

1. **Comment counts refetch the whole project on every view open (Mac).** `ProjectListView`, `KanbanBoardView` and
   `TableViewScreen` each run `.task(id:)` → `TableCommentCounts.load`, a paginated
   `GET /projects/{id}/views/{view}/tasks?expand=comment_count` for every task in the project, each time the view
   appears. The result then replaces `\.commentCounts` in the environment, which re-renders every row a second time
   (the second spike after each switch). Fix: keep the last server result per project in memory for one sync
   interval (60 s) and reuse it; only assign `commentCounts` when it differs.
2. **`AIStatus.refresh()` on every task open.** `TaskDetailView` (`.task`) calls it each time, which asks
   FoundationModels for availability and reassigns `reason` / `isOfferable` on an `@Observable`, invalidating every
   AI-gated view even when nothing changed. Fix: assign only on change, and refresh once per launch (Settings
   already refreshes on demand).
3. **Bucket assignments rewritten every pull.** `replaceBucketAssignmentsFromServer` does `INSERT OR REPLACE` for
   every task in every Kanban view each 60 s, even when unchanged (delete + insert per row, WAL churn). Small cost
   today (≈10 samples per cycle). Fix: `ON CONFLICT … DO UPDATE … WHERE` the bucket or position differs.

**Status (2026-12-07, uncommitted):** all three fixed. 1: `ServerCommentCounts` caches server counts per project
view for 60 s (local rows still merged on every read), and the three screens only assign changed counts; new test
`testServerCountsAreReusedWithinASyncInterval`. 2: `AIStatus.refresh()` writes only changed values (call sites kept,
so iOS behaves the same). 3: upsert with a `WHERE` that skips unchanged rows (checked in sqlite3). CriaKit builds
locally; tests and the app build need CI (no Xcode/XCTest on this Mac).

Not a problem: sync dedupes reads (`LiveValue` skips equal values), idle is quiet, memory is stable.

## UI / UX log

1. **Kanban card does not open on an accessibility press** (VoiceOver, Full Keyboard Access). A List row opens the
   detail pane; a Kanban card's `AXPress` does nothing. Likely the Command-click `highPriorityGesture` on the card's
   `Button` (`KanbanCardView.swift:267`). Mouse click not checked.
2. **Sidebar project rows expose no title or press action to accessibility.** Searching the window's AX tree for a
   project name finds nothing, and the rows offer no press action; Inbox/Today only respond to a raw click.
3. **Project header controls appear twice in the accessibility tree** (Share, project info, options) in List view,
   so VoiceOver reads them twice.
4. **Upcoming: the "Show month" chevron sits centred under Thursday**, so it reads as a marker for that day.
5. **Title shown twice on project screens** (toolbar and large header), while Today and Upcoming have no toolbar
   title. Pick one pattern.
6. **Task inspector mixes four control styles**: Due/Repeat/Priority are bare ⌃⌄ pop-ups, Start/End/Colour are
   bordered "None ⌄" pills, Reminders is an "Add" link, Labels a "+" button.
7. **Gantt: a bar at the right edge is clipped to a few points** ("Place Settings", 9 pt wide) with no hint that
   the chart scrolls.
8. **Kanban at ~1000 pt window width cuts the third column mid-card** with no scroll affordance.

**UI status (2026-12-07, uncommitted, not yet built: no Xcode on this Mac, CI is the first compile):**
1. Fixed: the card's accessibility action pushed onto `navigation`, which is nil on the Mac; it now uses `taskOpener`.
2. Fixed: `MacSidebarRowState` gives each row with a destination one combined element, a button trait and a press
   action that selects it.
3. Not changed: the header is a List section header, which AppKit mirrors as a floating group row. Moving it needs a
   visual check on a build.
4. Fixed on Mac: the toggle reads "Show month ⌄" / "Show week ⌃". iOS unchanged.
5. Fixed: project screens use `macHidesWindowTitle()`, like Today, Upcoming and task lists.
6. Fixed for the pop-ups: `InspectorPopUp` uses a plain button-style menu, so Project, Due, Repeat, Priority and
   Progress draw the same filled ⌃⌄ label as Start, End and Colour. Reminders "Add" and Labels "+" are add actions and
   stay as they are.
7, 8. Mac shows the system scrollers on the board and the undated Gantt strip (they flash on appear); iOS still hides
   them.

