-- What people wrote to the author, for reading it later. Nothing here is shared with the anonymous data of `cubeam-hisob`: another database, and no number in common.
CREATE TABLE IF NOT EXISTS messages (
  id INTEGER PRIMARY KEY,             -- the message's number in the author's chat
  at TEXT NOT NULL,                   -- UTC
  source TEXT NOT NULL,               -- app, telegram
  text TEXT NOT NULL,
  media TEXT,                         -- photo, voice…: the file itself stays in Telegram
  notice INTEGER NOT NULL DEFAULT 0,  -- whether the sender had been told that the rest is kept; without it the rest stays empty
  -- Who sent it. Only for threats and insults, never in ordinary reading.
  ip TEXT,                            -- goes after 90 days, unless the message is evidence
  person INTEGER, name TEXT, username TEXT,
  evidence INTEGER NOT NULL DEFAULT 0,
  blocked INTEGER NOT NULL DEFAULT 0  -- nothing more is taken from this address or person
);
CREATE INDEX IF NOT EXISTS barred ON messages (blocked) WHERE blocked = 1;
-- What Cubeam did on the sender's Mac, when they added it to a message: names are hidden before it is sent. Goes after 90 days.
CREATE TABLE IF NOT EXISTS journals (id INTEGER PRIMARY KEY, at TEXT NOT NULL, text TEXT NOT NULL);
-- Who has seen in Telegram what is kept.
CREATE TABLE IF NOT EXISTS told (person INTEGER PRIMARY KEY);
-- Ordinary reading, `read.mjs`.
CREATE VIEW IF NOT EXISTS reading AS SELECT id, at, source, text, media, evidence FROM messages;
