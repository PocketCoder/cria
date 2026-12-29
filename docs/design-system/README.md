# Cria Design System

> **In this repository.** Version 2 (below) is the current design; where older sections disagree, version 2 wins. The
> app is native Swift, so the shipped values are in
> [`ThemeTokens.swift`](../../ios-native/CriaKit/Sources/CriaKit/Design/ThemeTokens.swift) and
> [`CriaApp/Design/`](../../ios-native/CriaApp/CriaApp/Design/), and a few differ from `tokens.json`. The
> React components are a visual reference, not app code, and the new version 2 components are described here but not
> built in React.
>
> This is a copy of the design project's current core. The UI kits, handoff folders, uploads, migration notes, and
> `*.card.html` pages mentioned below are not included, and `_ds_bundle.js` holds only the components. Mentions of
> Tauri, React, and v0.13.0 refer to the earlier app on the `archive/tauri` branch.
>
> To look around, clone the repository, run `python3 -m http.server` in this folder, and open a page in `guidelines/`
> or a `components/<Name>/preview.html`. Pages load React and some fonts from the internet. Plus Jakarta Sans (OFL) and Lucide (ISC)
> have their licences beside them.

**Cria** is a native iOS and macOS client for [Vikunja](https://vikunja.io), the open-source, self-hostable task manager. It's offline-first: a local SQLite store syncs in the background. The explicit design goal is **Todoist parity**: warm paper canvas, white grouped cards, round checkboxes, a floating "+" button and a capsule tab bar. Its own identity comes from a purple accent and the llama ("cria" = baby alpaca/llama) app icon.

One codebase (Tauri 2 + React 18 + Tailwind v4 + Radix) ships two surfaces:
- **iPhone app**: single pane with a large-title header, floating capsule tab bar (Inbox · Today · Upcoming · Browse), FAB and bottom sheets.
- **Mac app**: three panes (glass sidebar | task list / board / table / gantt | glass inspector card), frameless window, status bar, tray, global quick-add ⌘⇧A.

## Sources
- Codebase: `cria/` (local mount). Key files: `src/styles/globals.css` (all tokens and surface classes), `src/components/ui/*` (primitives), `src/features/**` (screens), `src-tauri/icons/` (app icon). Also contains `real-vikunja-git/`, the upstream Vikunja server + web frontend, which was used as reference only.
- Uploaded: `uploads/icon.png` (app icon, identical to `src-tauri/icons/icon.png`).
- Package: `cria` v0.13.0.

## What changed vs. the app (per brief)
- **Purple-first palette.** The app currently uses a bluish violet `oklch(55% 0.18 285)`. This system re-anchors `--color-primary` on the **icon purple `#643B9F`** (the "Llama" scale) and adds supporting accents. The old value is kept as `--cria-violet-legacy`.
- **Font.** **Onest** is the new default (`--font-sans`, from Google Fonts). Plus Jakarta Sans, which the app ships today and is bundled here, plus Figtree and Instrument Sans, are available through `data-font="jakarta|figtree|instrument"` on any container.
- **Dark-mode purple.** Text and ticks on purple fills always use `--color-primary-foreground`: white on `#643B9F` in light mode, and dark ink (`--llama-950`) on `--llama-400` in dark mode. Never hard-code white on purple.

---

## Version 2: calm by default (December 2026)
v2 moves the system from Todoist parity toward the restraint of Things 3 and the reading quality of Bear. Llama purple, Onest and the warm Fleece canvas stay. Where this README's older sections disagree, this section wins.

1. **Content sits on the canvas.** Task lists are rows on `color-background` with no white grouped cards. Hairlines appear only under section headings. One card at a time: an opened task, a sheet or a popover. Inset grouped lists stay for Settings and form sheets.
2. **Reading face.** Newsreader (`--font-reading`, OFL) for task descriptions, project descriptions and comments: 17px on iOS, 15px on the Mac, line height about 1.55, measure 64ch. Headings and code inside notes stay in the UI face.
3. **Type scale.** Fewer, larger steps: 34 / 21 / 16 (iOS body) / 14.5 (Mac body) / 12.5 metadata. Nothing below 12px: the 11, 10 and 9px tiers are retired.
4. **Three radii.** `radius-control` 8, `radius-card` 14 (Mac) or `radius-card-ios` 22, and `radius-full`.
5. **Due and Starts.** The due date decides the day, so its chip leads: a calendar in the accent, coral (`color-deadline`) once it is today or past, and it always says "Due". The start date is optional, muted, and says "Starts". The two are edited in one Dates sheet. Heather and Plum are label and project colours only.
6. **Glass on floating chrome only.** Tab bar, plus button, toolbar circles, Quick Find and popovers. The Mac sidebar is a solid, slightly darker Fleece.
7. **Quieter completion.** The check pops and the tick draws; the ring burst and sparks are gone. The row waits about a second before it leaves, and a second tap in that time takes it back.
8. **Components.** Added: TaskCard (a task opened in place), SectionHeading (15px semibold in the accent, hairline under), ProgressPie (project progress, filled clockwise), DueChip, StartsChip, MagicPlus (tap, or drag to insert), QuickFind. Retired for task lists: InsetList. The Mac floating inspector becomes an option rather than the default detail view.
9. **Today.** Today splits into Today and **This Evening** (timed tasks due from 18:00, `color-evening` moon). Today's title carries the filled marigold star (`color-today`).

Mockups: the "Cria redesign mockups (iOS and Mac)" design canvas.

---

## CONTENT FUNDAMENTALS
- **Voice:** plain, calm, helpful. Talks to the user as **"you"**. The app never says "I" or "we". Examples: "Connect Cria to your Vikunja instance with an API token." · "Create one in Vikunja's web UI under Settings → API Tokens." · "Couldn't reach the server. Check the URL and your connection."
- **Casing:** Title Case for sheet actions and buttons that mirror iOS ("Select Task", "Move To…", "Copy Link to Task", "Delete Task"). Sentence case for everything else ("Mark task done", "Set due date", "New project", "Sign in"). Section eyebrows are UPPERCASE in CSS only ("Smart Views" → SMART VIEWS).
- **Errors** are short and fixable, with contractions: "That was rejected. Double-check your credentials.", "Couldn't refresh.", "Paste a share link or its code."
- **States:** a real ellipsis marks progress ("Loading…", "Syncing…", "Signing in…"). Counts are bare numbers ("12", "2/5", "3 tasks"). Status line: "Synced with server" / "Syncing… 2 pending mutations" / "Offline".
- **Placeholders** show real input: "Task name", "Description", "Search tasks…  ⌘F", "https://vikunja.example.com", and the quick-add grammar demo "Buy milk tomorrow *groceries !2 @alice +Personal".
- **Undo over confirm:** deletes show "Deleted “Pay rent”  Undo" instead of asking first.
- **Dates:** en-GB short, "d MMM" and "d MMM, HH:mm" ("12 Mar, 09:00"), rendered as "Due 12 Mar".
- **No emoji.** Unicode shows up only as ✓ (selected), – (none), × (remove), … and ⌘⇧ in shortcut hints.
- **Vibe:** quiet productivity with a little warmth from the llama. Keep copy terse and never cute.

## VISUAL FOUNDATIONS
- **Colour:** a warm off-white canvas (`--fleece-50`, hue 95) with pure-white cards on top. Ink and greys are tinted toward violet (hue 285), so they read warm rather than clinical. **Llama purple** `#643B9F` is the only brand accent. Use it for primary buttons, the FAB, checked checkboxes, the active tab, links, focus rings and progress fills. Supporting hues (Heather, Plum, Sky, Meadow, Marigold, Coral) carry meaning only: the priority ramp (sky→meadow→marigold→orange→coral), feedback colours, and project/label dots. Dark mode uses a deep violet-black canvas (`oklch 15% .012 285`), cards 4% lighter, and a lighter purple accent (`--llama-300`).
- **Type (v1; see v2 items 2 and 3):** Onest (default; Plus Jakarta Sans is the app's current face). The body is **14px**, tracking −0.006em. Metadata uses sub-12px tiers (11 caption, 10 footnote, 9 micro). Titles are semibold 600 (never bold 700), with slight negative tracking: 34px iOS large title (−0.025em), 20px sheet title, 16px view title. Eyebrows are 10px/600 uppercase with +0.025em tracking.
- **Backgrounds:** flat colour only. No images, gradients, patterns or textures. The llama icon is the only illustration and appears in empty states and on login.
- **Cards (v1; v2 puts lists on the canvas):** `surface-card`: white, 1px hairline `--color-border`, **16px radius**, very soft two-layer shadow (1px/2px at 4% + 4px/16px at 5%). iOS inset lists have a 10px radius, no shadow, and a hairline between rows. Kanban buckets have an 8px radius, a hairline and a 5% accent tint. Kanban cards have a 6px radius and a hairline.
- **Corner radii (v1, superseded by v2 item 4):** 6px for controls (buttons, inputs, nav rows, menus), 8px for picker rows and segmented tracks, 10px for inset lists, 16px for cards, sheets and the inspector, 26px for the tab bar, and full rounding for chips, pills, checkboxes, dots and the FAB.
- **Borders:** 1px hairlines everywhere (0.5px on the tab bar). Dividers in lists are inset hairlines, and the last row has none. Dashed borders mean "add something" (add bucket).
- **Shadows:** kept minimal. Cards barely lift. Floating objects get more: the tab bar (8/28 −8 at 22%), the FAB (a purple-tinted glow, 4/12 at 35% primary), sheets (upward 30px), and the inspector (10/40 at 45%). There are no inner shadows.
- **Transparency and blur:** used only on the navigation layer, following Apple's Liquid Glass guidance: the sidebar (native NSGlassEffectView on macOS 26, 62% frosted tint), popovers and the inspector (`--glass-bg` 72% + 14px blur), and sheet backdrops (30% black + 4px blur). Content always stays opaque.
- **Hover:** list rows get a soft wash (`--color-muted`, or 5% accent on task rows). Filled buttons drop to 90% opacity. The FAB brightens 6%. Row actions (rename/delete) fade in on hover (150ms) and always show on touch.
- **Press:** the FAB scales to 0.94 on the snappy spring. Touch rows use the muted wash. There's no colour shift on text.
- **Focus:** a 2px ring in `--color-ring` with a 2px offset. Keyboard row focus uses an inset 1px primary ring.
- **Selection:** the selected row gets a 10% accent tint. The selected nav item gets muted fill and medium weight.
- **Motion:** iOS springs. `--spring-snappy` cubic-bezier(.32,.72,0,1) drives sheets (300–350ms slide-up), the large-title collapse and FAB press. The inspector slides in over 180ms ease-out (12px + scale .99). Hover transitions run 120–150ms. There are no bounces and no looping animation, except the pulsing sync dot. Reduced motion is honoured.
- **Joy layer (added; v2 drops the burst and sparks).** Motion should feel springy and a little celebratory, never slow. Tokens: `--spring-bouncy` (overshoot, for small things: toggles, press release, icons), `--spring-soft` (gentle overshoot, for indicators and pop-ins), `--duration-slide` 260ms, `--duration-pop` 360ms, `--duration-celebrate` 560ms.
  - *Complete a task:* the check pops (1→1.28→0.92→1), the tick draws in, a purple ring bursts out with six sparks, the title gets a left-to-right strike, the row glows faintly purple and then fades to 60%.
  - *Segmented controls and the priority picker:* the selected fill slides between options. The priority fill changes colour as it moves and the new flag wiggles.
  - *Tab bar:* the active icon hops. *FAB:* the + rotates 90° on hover and springs on press. *Buttons:* press to 0.97, release with a bounce. *Switch:* the thumb springs across.
  - *Overlays:* popovers and context menus pop in from their anchor corner. Dialogs scale up from 0.96. The undo toast rises in. Sheets keep the snappy slide.
  - `prefers-reduced-motion` turns every animation into an instant change.
- **Layout:** phone: large title header, content, floating tab bar 8px above the safe area, FAB bottom-right at 92px. Mac: 76px traffic-light inset, 208px sidebar, list rows padded 28px left (+28px per subtask level), 420px inspector floating with a 16px margin, 1-line status bar.
- **Imagery vibe:** none apart from the icon, which is a hand-drawn black-outline white llama on flat purple. It's friendly and slightly playful. Don't add stock photography.

## ICONOGRAPHY
- The app uses **Lucide** (`lucide-react@0.460`), 2px stroke, round caps. This system loads the same set from CDN (`https://unpkg.com/lucide@0.460.0/dist/umd/lucide.min.js`) and renders it through the `Icon` component. The codebase has no custom SVG sprite or icon font.
- **Sizes:** 12px in the metadata line (paperclip, refresh-cw, square-check), 14px in sidebar, menus and pills, 16px in toolbars, 20px in the iOS tab bar and action rows, 28px/stroke 2.5 for the FAB plus.
- **Common glyphs:** inbox, calendar (Today), calendar-days (Upcoming), layout-grid (Browse), star (Favorites), list-filter, plus, search, ellipsis, bell, settings, panel-left, flag (priority, filled when set), tags, refresh-cw (repeat), paperclip, pencil, trash-2, copy, external-link, circle-check, chevron-right/down, x, undo-2, camera, arrow-up (send), cloud-off / cloud-upload / cloud-alert (sync state).
- Icons are **muted-foreground** by default and turn **purple** when active. Flags take the priority colour.
- **Colour dots** (8–12px circles) stand in for icons on projects and labels.
- Emoji are never used. Unicode ✓ marks the selected option in pickers.
- **Logo:** there's no drawn wordmark. The mark is the app icon (`assets/app-icon.png`). Next to it, set "Cria" in Onest 700 with −0.03em tracking.

---

## Index
- `styles.css`: entry point (imports only) → `tokens/fonts.css`, `colors.css`, `typography.css`, `spacing.css` (spacing, radii, shadows), `motion.css`, `base.css`
- `fonts/`: Plus Jakarta Sans variable woff2 (normal and italic)
- `assets/`: `app-icon.png` (512), `app-icon-256.png`, `tray-icon-idle.png`
- `guidelines/`: foundation specimen cards (Colors, Type, Spacing, Brand)
- `components/`: React primitives (see below), one `*.card.html` per folder
- `ui_kits/ios/`: iPhone click-through (`index.html`)
- `ui_kits/macos/`: Mac three-pane click-through (`index.html`)
- `thumbnail.html`, `assets/notes/SKILL.from-standalone.md`

## Components
- **core/**: Button, Input, Label, Select, Switch, Icon
- **overlays/**: Popover (+ PopoverItem), ContextMenu (+ MenuPanel), Sheet, Dialog, UndoToast
- **tasks/**: TaskRow, TaskCheck, LabelChips, PrioritySelect, PickerPill, Calendar, UserSearch
- **navigation/**: TabBar, Fab, NavItem, SectionHeader, SegmentedControl
- **surfaces/**: SurfaceCard, ListRow, InsetList, ActionRow

Source mapping: `ui/button|input|label|select|switch|popover|context-menu|calendar|priority-select|user-search` map 1:1. `PickerPill` covers the shared trigger of `DatePicker`, `label-picker`, `reminder-pill` and `recurrence-picker`. TaskRow, TaskCheck, LabelChips, TabBar, Fab, NavItem, SegmentedControl (ViewSwitcher + login tabs), SurfaceCard/ListRow (`.surface-card`/`.list-row`), InsetList/ActionRow (`.inset-list`, TaskActionSheet), Sheet, Dialog and UndoToast come from feature files and `globals.css` classes.

### Intentional additions
- **Icon**: wraps the Lucide CDN build because `lucide-react` can't be bundled here.
- **SectionHeader**: extracts the uppercase eyebrow the app repeats inline across sidebar, lists and sheets.

## Files
- `tokens.json` is the single source for colour (Light and Dark themes), spacing, radii, shadows and the type scale; `tokens.css` is compiled from it. Switch theme with `data-theme="dark"` on `<html>` or any container.
- `components/bundle.css` loads after `tokens.css`. It holds what tokens.json can't: the Google Fonts import (Onest, Figtree, Instrument Sans), the `--text-*`, `--weight-*`, `--tracking-*` and `--leading-*` variables, `--glass-blur`, the motion tokens and keyframes, the `data-font` switch and base element styles.
- Components: `components/<Comp>/README.md` (usage) and `components/<Comp>/preview.html` (live preview) per component. Load React 18, then `components/lib/lucide.min.js` (Lucide 0.460.0, needed by `Icon`), then `_ds_bundle.js`, which defines `window.CriaDesignSystem_9331bd`. Sources and types stay at `components/<group>/<Comp>.jsx` and `.d.ts`.
- `styles.css` and `tokens/*.css` are the original stylesheets. The UI kits, handoff folders, `guidelines/` and the `*.card.html` pages still load them, so a token changed in `tokens.json` does not reach those pages.
- Migration notes: `assets/notes/COMPONENTS.md`, `assets/notes/MIGRATION-REPORT.md`.

