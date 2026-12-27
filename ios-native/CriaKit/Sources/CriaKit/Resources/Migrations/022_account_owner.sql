-- 022_account_owner.sql
--
-- Which server and account this database belongs to. Server ids are only
-- unique per server, and the outbox holds one person's changes, so neither may
-- be used with another sign-in. One row; none until the first sign-in.
CREATE TABLE IF NOT EXISTS account_owner (
    id          INTEGER PRIMARY KEY CHECK (id = 1),
    server      TEXT NOT NULL,
    account     TEXT
);
