-- Play counts: totals per UTC day. No address, device, session, time of day or raw request.
CREATE TABLE daily_counts (
  day TEXT NOT NULL,
  event TEXT NOT NULL,
  bucket TEXT NOT NULL,
  hits INTEGER NOT NULL CHECK(hits > 0),
  PRIMARY KEY(day,event,bucket)
) WITHOUT ROWID;
CREATE TABLE daily_budget (
  day TEXT NOT NULL,
  kind TEXT NOT NULL CHECK(kind IN ('events','notes','names')),
  used INTEGER NOT NULL CHECK(used >= 0),
  admitted INTEGER NOT NULL CHECK(admitted IN (0,1)),
  PRIMARY KEY(day,kind)
) WITHOUT ROWID;

-- Notes from players: the day, their words and how far they had come.
CREATE TABLE notes (
  id INTEGER PRIMARY KEY,
  day TEXT NOT NULL,
  stop TEXT NOT NULL,
  wish TEXT NOT NULL CHECK(length(wish) <= 300),
  skies INTEGER NOT NULL,
  flights TEXT NOT NULL
);

-- Ranking of the challenge. The key that owns a name is kept only as a hash.
CREATE TABLE rank_players (
  name TEXT COLLATE NOCASE PRIMARY KEY NOT NULL,
  key_hash TEXT NOT NULL CHECK(length(key_hash)=64),
  hidden INTEGER NOT NULL DEFAULT 0 CHECK(hidden IN (0,1)),
  UNIQUE(name,hidden)
);
CREATE TABLE rank_scores (
  name TEXT COLLATE NOCASE NOT NULL,
  hidden INTEGER NOT NULL,
  rev INTEGER NOT NULL,
  board TEXT NOT NULL CHECK(board IN ('normal','hard')),
  score INTEGER NOT NULL,
  sky INTEGER NOT NULL,
  hero INTEGER NOT NULL,
  weapon INTEGER NOT NULL,
  reached_at INTEGER NOT NULL,
  PRIMARY KEY(name,rev,board),
  FOREIGN KEY(name,hidden) REFERENCES rank_players(name,hidden) ON UPDATE CASCADE ON DELETE CASCADE
);
CREATE INDEX rank_top ON rank_scores(rev,board,hidden,score DESC,reached_at,name);
