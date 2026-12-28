-- 021_task_unread.sql
--
-- Whether a task has comments from someone else that this user has not read
-- (Vikunja's `is_unread`, read with `expand=is_unread`, 1.0.0-rc-3 and later).
-- Server-owned: the pull writes it, opening the task clears it, and it never
-- goes through the outbox.
ALTER TABLE tasks ADD COLUMN is_unread INTEGER NOT NULL DEFAULT 0;
