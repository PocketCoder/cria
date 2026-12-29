# Roadmap

What Cria doesn't do yet. There are no dates; order within a list means nothing. Ideas and votes are welcome in the
[issues](https://github.com/PocketCoder/cria/issues).

## Vikunja features still missing

- OpenID Connect / SSO sign-in, so servers that only allow SSO don't work yet. Registration and password reset.
- Importing from Todoist, Trello, Microsoft To Do, TickTick, WeKan, Planka, CSV, or a Vikunja export.
- Project and user webhooks, and the admin panel.
- Emoji autocomplete, and alt text for images.
- The Atom feed for notifications.
- Resending or cancelling a pending email change.

## Ideas

- A calendar layout with time blocking and device calendar events.
- History of completed tasks, with stats.
- Dragging a task from one list section into another.
- An Apple Watch app.
- On the Mac: a share extension and an "Add to Cria" service.
- Focus filters, task templates, and tasks from PDFs or pasted text.
- Translations. Both apps are English only.

## Releases

- Notarising the Mac app, so macOS doesn't block its first launch.
- A full check of the Mac app against the archived Tauri app.

## Known limits

- **Sync is a regular poll, not live.** Vikunja's WebSocket only sends notifications and timers, not task changes.
- **Stored notifications can be marked read but not cleared.** Vikunja has no endpoint for it.
- **Quick add can't read "every weekday" or "every mon, fri".** Vikunja can't store a set of weekdays.
- **Attachments need a connection to upload** ([#43](https://github.com/PocketCoder/cria/issues/43)).
- **A first sync can miss links between tasks** until they sync again
  ([#127](https://github.com/PocketCoder/cria/issues/127)).

Notes on how the apps were built are in [`docs/DEVELOPMENT-NOTES.md`](docs/DEVELOPMENT-NOTES.md).
