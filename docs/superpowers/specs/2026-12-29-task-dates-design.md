# Clearer task dates

**Approved 29 December 2026** (option A of the "Cria: clearer task dates" mock-ups).

## Why

Today and Upcoming place a task by its due date alone, but the open card gave the start date ("When") the brighter chip
and called the due date a "Deadline". It was unclear which date was which, and which one decided the day.

## Approaches

- **A, chosen: the due date decides the day.** One prominent Due chip, an optional Starts. No change to grouping or sync.
- **B: a separate "Do" date decides the day.** Good for planning ahead, but still two dates to manage, and existing
  tasks would move to other days. Not chosen.

## Design

- **Words:** `due_date` is "Due" (noun: "due date"), `start_date` is "Starts" ("start date"). "Deadline" and "When" go.
- **Chips say what they mean:** "Due tomorrow, 09:00", "Due tomorrow, 09:00 to 10:00", "Overdue, yesterday", "Starts
  Friday", "Started". Due has the calendar, in the accent, red once today or past. Starts is muted.
- **Starts stays out of the way:** no chip when unset, or when it is the same day as the due date.
- **One Dates sheet** edits both, says where the task will appear, and saves on the tick. A start cannot be after the
  due date; moving the due date before the start clears the start, in view.
- **No "from":** reminders are "before it's due" or "at a set time"; a custom repeat asks what happens "If I finish late".
- iPhone, Mac, quick add and widgets share the wording (`TaskDateText`). Dates keep the format chosen in Settings.

## Not in scope

Which day a task falls under, sync, the quick-add grammar, and the timeline's due flags.
