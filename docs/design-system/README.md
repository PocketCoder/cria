# Cria Design System

The rules the app follows. The app is native Swift, so the shipped values are in
[`ThemeTokens.swift`](../../ios-native/CriaKit/Sources/CriaKit/Design/ThemeTokens.swift) and
[`CriaApp/Design/`](../../ios-native/CriaApp/CriaApp/Design/); a few differ from [`tokens.json`](tokens.json), the design
project's own values.

The version 1 rules and the React components, stylesheets, fonts, and specimen pages are in git history:
`git show 9e02e23e:docs/design-system/README.md`, or `git checkout 9e02e23e -- docs/design-system` for the whole folder.

## Version 2: calm by default (December 2026)
v2 moves the system from Todoist parity toward the restraint of Things 3 and the reading quality of Bear. Llama purple, Onest and the warm Fleece canvas stay.

1. **Content sits on the canvas.** Task lists are rows on `color-background` with no white grouped cards. Hairlines appear only under section headings. One card at a time: an opened task, a sheet or a popover. Inset grouped lists stay for Settings and form sheets.
2. **Reading face.** Newsreader (OFL) for task descriptions, project descriptions and comments: 17px on iOS, 15px on the Mac, line height about 1.55, measure 64ch. Headings and code inside notes stay in the UI face.
3. **Type scale.** Fewer, larger steps: 34 / 21 / 16 (iOS body) / 14.5 (Mac body) / 12.5 metadata. Nothing below 12px: the 11, 10 and 9px tiers are retired.
4. **Three radii.** `radius-control` 8, `radius-card` 14 (Mac) or `radius-card-ios` 22, and `radius-full`.
5. **Due and Starts.** The due date decides the day, so its chip leads: a calendar in the accent, coral (`color-deadline`) once it is today or past, and it always says "Due". The start date is optional, muted, and says "Starts". The two are edited in one Dates sheet. Heather and Plum are label and project colours only.
6. **Glass on floating chrome only.** Tab bar, plus button, toolbar circles, Quick Find and popovers. The Mac sidebar is a solid, slightly darker Fleece.
7. **Quieter completion.** The check pops and the tick draws; the ring burst and sparks are gone. The row waits about a second before it leaves, and a second tap in that time takes it back.
8. **Components.** Added: TaskCard (a task opened in place), SectionHeading (15px semibold in the accent, hairline under), ProgressPie (project progress, filled clockwise), DueChip, StartsChip, MagicPlus (tap, or drag to insert), QuickFind. Retired for task lists: InsetList. The Mac floating inspector becomes an option rather than the default detail view.
9. **Today.** Today splits into Today and **This Evening** (timed tasks due from 18:00, `color-evening` moon). Today's title carries the filled marigold star (`color-today`).

Mockups: the "Cria redesign mockups (iOS and Mac)" design canvas.

## Words
- **Voice:** plain, calm, helpful. Talks to the user as **"you"**. The app never says "I" or "we". Examples: "Connect Cria to your Vikunja instance with an API token." · "Create one in Vikunja's web UI under Settings → API Tokens." · "Couldn't reach the server. Check the URL and your connection."
- **Casing:** Title Case for sheet actions and buttons that mirror iOS ("Select Task", "Move To…", "Copy Link to Task", "Delete Task"). Sentence case for everything else ("Mark task done", "Set due date", "New project", "Sign in").
- **Errors** are short and fixable, with contractions: "That was rejected. Double-check your credentials.", "Couldn't refresh.", "Paste a share link or its code."
- **States:** a real ellipsis marks progress ("Loading…", "Syncing…", "Signing in…"). Counts are bare numbers ("12", "2/5", "3 tasks"). Status line: "Synced with server" / "Syncing… 2 pending mutations" / "Offline".
- **Placeholders** show real input: "Task name", "Description", "Search tasks…  ⌘F", "https://vikunja.example.com", and the quick-add grammar demo "Buy milk tomorrow *groceries !2 @alice +Personal".
- **Undo over confirm:** deletes show "Deleted “Pay rent”  Undo" instead of asking first.
- **Dates:** en-GB short, "d MMM" and "d MMM, HH:mm" ("12 Mar, 09:00"), rendered as "Due 12 Mar".
- **No emoji.** Unicode shows up only as ✓ (selected), – (none), × (remove), … and ⌘⇧ in shortcut hints.
- **Vibe:** quiet productivity with a little warmth from the llama. Keep copy terse and never cute.

## Look
- **Colour:** a warm off-white canvas with pure-white cards on top. Ink and greys are tinted toward violet (hue 285), so they read warm rather than clinical. **Llama purple** `#643B9F` is the only brand accent. Use it for primary buttons, the FAB, checked checkboxes, the active tab, links, focus rings and progress fills. Supporting hues (Heather, Plum, Sky, Meadow, Marigold, Coral) carry meaning only: the priority ramp (sky→meadow→marigold→orange→coral), feedback colours, and project/label dots. Dark mode uses a deep violet-black canvas (`oklch 15% .012 285`), cards 4% lighter, and a lighter purple accent.
- **Backgrounds:** flat colour only. No images, gradients, patterns or textures. The llama icon is the only illustration and appears in empty states and on login.
- **Imagery vibe:** none apart from the icon, which is a hand-drawn black-outline white llama on flat purple. It's friendly and slightly playful. Don't add stock photography.
- **Colour dots** (8–12px circles) stand in for icons on projects and labels.
- **Icons** are SF Symbols, muted by default and purple when active. `TaskSymbol` names the ones that carry meaning (due, starts, priority).
- **Logo:** there's no drawn wordmark. The mark is the app icon (`assets/app-icon.png`). Next to it, set "Cria" in Onest 700 with −0.03em tracking.
