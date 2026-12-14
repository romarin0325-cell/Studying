CREATE TABLE rank_players (
  id TEXT COLLATE NOCASE PRIMARY KEY NOT NULL,
  key_hash TEXT NOT NULL CHECK(length(key_hash)=64),
  created_at INTEGER NOT NULL DEFAULT (unixepoch()),
  hidden INTEGER NOT NULL DEFAULT 0 CHECK(hidden IN (0,1)),
  UNIQUE(id,hidden)
);
CREATE INDEX rank_newest ON rank_players(created_at DESC);

-- Deleting an account frees a slot, never a daily registration.
CREATE TABLE rank_budget (
  singleton INTEGER PRIMARY KEY CHECK(singleton=1),
  day TEXT NOT NULL,
  used INTEGER NOT NULL,
  total INTEGER NOT NULL
);
INSERT INTO rank_budget VALUES(1,date('now'),0,0);
CREATE TRIGGER rank_registered AFTER INSERT ON rank_players BEGIN
  UPDATE rank_budget SET total=total+1,day=date('now'),used=CASE WHEN day=date('now') THEN used+1 ELSE 1 END;
END;
CREATE TRIGGER rank_removed AFTER DELETE ON rank_players BEGIN
  UPDATE rank_budget SET total=total-1;
END;

-- Cascading visibility lets the ordered index skip even large blocks of hidden players.
CREATE TABLE rank_scores (
  id TEXT COLLATE NOCASE NOT NULL,
  hidden INTEGER NOT NULL,
  rev INTEGER NOT NULL,
  board TEXT NOT NULL CHECK(board IN ('stage','draft','rush')),
  cleared INTEGER, perfect INTEGER, waves INTEGER, seconds INTEGER,
  reached_at INTEGER NOT NULL,
  -- Smaller tuples win. Untimed wave 18 follows even the slowest valid clear.
  progress_order INTEGER GENERATED ALWAYS AS (-coalesce(cleared,waves)) VIRTUAL,
  tie_order INTEGER GENERATED ALWAYS AS (coalesce(-perfect,seconds,21601)) VIRTUAL,
  PRIMARY KEY(id,rev,board),
  FOREIGN KEY(id,hidden) REFERENCES rank_players(id,hidden) ON UPDATE CASCADE ON DELETE CASCADE
);
CREATE INDEX rank_top ON rank_scores(rev,board,hidden,progress_order,tie_order,reached_at,id);
CREATE INDEX rank_clock ON rank_scores(reached_at);
